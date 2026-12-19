# Immich

This **unofficial** chart deploys [Immich](https://immich.app/) and
is targeted at an audience which wants to have some lower level control over the deployment.

## Prerequisites

This chart requires:

- a PostgreSQL database with `pgvector` (>= 0.7) or [`VectorChord`](https://immich.app/docs/administration/postgres-standalone/#migrating-to-vectorchord) extension installed
- a Redis instance

## Usage

You can install this chart by running the following command:

```bash
helm repo add secustor https://secustor.dev/helm-charts
helm install my-release secustor/immich
# or directly the OCI registry
helm install my-release oci://ghcr.io/secustor/helm-charts/immich
```

## Example

This example assumes that the CloudNativePG operator has been deployed and configured.

You will:

- Create secrets for PostgreSQL and Redis
- Request a PostgreSQL instance with the `pgvector` extension
- Deploy a Redis instance
- Deploy Immich

Value files can be found in the [`example` directory](https://github.com/secustor/helm-charts/tree/main/charts/immich/example).

### PostgreSQL

This assumes you have [CloudNativePG](https://cloudnative-pg.io/)
installed and configured.

```bash
kubectl create -f example/postgres.yaml
```

### Redis

Create the static password secret for Redis.

```bash
kubectl create -f example/redis-secret.yaml
```

Install the Redis chart.

```bash
helm install immich-redis registry-1.docker.io/bitnamicharts/redis -f example/redis-values.yaml
```

### Immich

Install the Immich chart.

```bash
helm install immich oci://ghcr.io/secustor/helm-charts/immich -f example/immich-values.yaml
```

## Upgrading

### To 3.0.0 (Immich v4)

Follow the [official migration guide](https://immich.app/blog/v4-migration).
**Back up your database first**: migrations run on startup and rollback means restoring the backup.

- pgvector must be >= 0.7 (VectorChord >= 0.3 is unchanged). Immich checks the version available in the Postgres image and refuses to start below 0.7.
  Check with `SELECT name, default_version, installed_version FROM pg_available_extensions WHERE name='vector';`.
  If the installed version is older than the available one, Immich runs `ALTER EXTENSION UPDATE` itself, which needs a superuser role.
- Postgres 19 is optional. For CloudNativePG or external databases use the normal Postgres major upgrade or backup/restore; the `-upgrade` image targets docker-compose.
- The machine learning model revision defaults to `v2`, so models are downloaded again.
  Air-gapped installs can set `MACHINE_LEARNING_MODEL_REVISION=main` to keep the old models.
- New `server.cache` option mounts an emptyDir at `/cache`, as recommended by Immich. If you already mount `/cache` through `server.pvcVolumes` or `server.volumes`, set `server.cache.enabled: false` to avoid a conflict.
- `IMMICH_HELMET_FILE` now defaults to true: the server sends CSP/HSTS headers and blocks cross-origin framing.
- Deprecated but still working: `IMMICH_LOG_LEVEL` (use `IMMICH_CONFIG_LOGGING_LEVEL`), `IMMICH_MACHINE_LEARNING_ENABLED` (use `IMMICH_CONFIG_MACHINE_LEARNING_ENABLED`), `IMMICH_MACHINE_LEARNING_URL` (use `IMMICH_CONFIG_MACHINE_LEARNING_URLS`).
- Mobile apps on v2 cannot connect to a v4 server; update them.
