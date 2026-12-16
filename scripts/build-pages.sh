#!/usr/bin/env bash
# Builds the GitHub Pages site of the Helm repository.
# The index is rebuilt from the chart packages attached to the GitHub releases,
# so it does not depend on a previously deployed index.
#
# Usage: scripts/build-pages.sh [output-dir]
# Requires: gh, helm, yq, jq, curl and GITHUB_REPOSITORY (e.g. secustor/helm-charts)
set -euo pipefail

repo="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY must be set}"
out="${1:-_site}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

index="$work/index.yaml"
packages="$work/packages.tsv"

# one line per chart package: tag, release date, file name, download url
# shellcheck disable=SC2016 # jq variables
gh api --paginate "repos/$repo/releases" --jq '
  .[]
  | select(.draft | not)
  | .tag_name as $tag
  | .published_at as $published
  | .assets[]
  | select(.name | endswith(".tgz"))
  | [$tag, $published, .name, .browser_download_url]
  | @tsv' >"$packages"

if [[ ! -s "$packages" ]]; then
  echo "No chart packages found in the releases of $repo" >&2
  exit 1
fi

# download all packages in parallel, each release into its own directory
while IFS=$'\t' read -r tag _ name url; do
  mkdir -p "$work/packages/$tag"
  printf 'url = "%s"\noutput = "%s"\n' "$url" "$work/packages/$tag/$name"
done <"$packages" >"$work/curl.cfg"
curl -fsSL --retry 3 --parallel --parallel-max 10 --fail-early --config "$work/curl.cfg"

while IFS=$'\t' read -r tag _ name url; do
  dir="$work/packages/$tag"
  if [[ ! -s "$dir/$name" ]]; then
    echo "Download of $url failed" >&2
    exit 1
  fi

  merge=()
  if [[ -f "$index" ]]; then
    merge=(--merge "$index")
  fi
  helm repo index "$dir" --url "${url%/*}" "${merge[@]}"
  mv "$dir/index.yaml" "$index"

  echo "Indexed $name ($tag)"
done <"$packages"

# helm sets "created" to the current time; use the release date to keep the index stable
jq -Rn '[inputs | split("\t") | {(.[3]): .[1]}] | add' "$packages" >"$work/created.json"
CREATED_FILE="$work/created.json" yq -i \
  'load(strenv(CREATED_FILE)) as $created | .entries[][] |= (.created = $created[.urls[0]])' "$index"

mkdir -p "$out"
mv "$index" "$out/index.yaml"
cp artifacthub-repo.yml "$out/"
echo "Built $out/index.yaml with $(wc -l <"$packages" | tr -d ' ') chart versions"
