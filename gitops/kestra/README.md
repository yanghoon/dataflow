# Component Group `kestra`

Kestra 2.0.9 with the Lakehouse transform (ADR gitops/0004). Needs only the `common` group.
This group is not in the root `helmfile.yaml`: it does not depend on `airbyte`, so install it alone. Run the commands below from `gitops/`.

| release | content |
|---|---|
| `kestra-db` | Kestra External Database (CNPG, PostgreSQL 16). Secret `kestra-db-app` |
| `registry-pull` | pull Secret for the Registry Address (`puller` account) |
| `kestra-s3` | Secret `kestra-secrets` (internal storage keys, basic-auth, `lakehouse.env`) and the Job that creates bucket `kestra` |
| `kestra` | standalone Pod. Repository/queue: PostgreSQL. Internal storage: S3 bucket `kestra` |
| `kestra-route` | `http://kestra.localhost`. Its postsync hook runs `deploy.sh` |

## 1. Install

```bash
docker login registry.localhost:10500 -u admin    # once
./kestra/duckdb/push.sh                          # 1. DuckDB CLI + extensions image (Local Registry Push)
helmfile -f kestra/helmfile.yaml.gotmpl sync     # 2. install; then deploy.sh uploads SQL and flows
```

> **NOTE:** The first start pulls the full Kestra image (about 5GB). It can take more than 10 minutes.

### Two S3 connections

Kestra uses two S3 connections. They can be different servers, buckets and keys. Set them in `defaults.yaml`, or add the same keys to `environments/local.secret.yaml` (it wins).

| values | used by | default |
|---|---|---|
| `kestra.storage.*` | Kestra internal storage (execution files, Namespace files) | `common` S3, bucket `kestra` |
| `kestra.lakehouse.*` | DuckDB: bronze, silver, gold (`config/lakehouse.env`) | `common` S3, `s3://local` |

An empty `accessKey`/`secretKey` uses the `common` keys (`s3.accessKey`, `s3.secretKey`). If you do not own the internal storage S3, set `kestra.storage.createBucket: false` and create the bucket first.

Example: bronze on another S3.

```yaml
# environments/local.secret.yaml
kestra:
  lakehouse:
    endpoint: http://minio.example.internal:9000
    dataRoot: s3://lake
    accessKey: <key>
    secretKey: <secret>
```

Then run `helmfile -f kestra/helmfile.yaml.gotmpl sync` (it runs `deploy.sh`).

## 2. Change SQL or flows

```bash
./kestra/deploy.sh
```

`deploy.sh` uploads to namespace `dataflow.transform`:

| source | Kestra |
|---|---|
| `kestra/flows/*.yml` | flows `pipeline`, `jaffle_shop` |
| `lakehouse/pipeline/` (no dot files) | Namespace files `pipeline/` (replaced) |
| Secret `kestra-secrets` key `lakehouse.env` (`kestra.lakehouse.*`) | Namespace file `config/lakehouse.env` (`DATA_ROOT`, `SOURCE_ROOT`, `S3_*`) |

> **WARNING:** `config/lakehouse.env` has the Lakehouse S3 keys. Everyone who can log in to Kestra can read them.

## 3. Run

`http://kestra.localhost`, account `kestra.admin` in `defaults.yaml` (default `admin@dataflow.local` / `Admin1234`).
To change it, add `kestra.admin` to `environments/local.secret.yaml` and sync.

Flow `dataflow.transform.jaffle_shop`, input `files`:

| `files` | runs |
|---|---|
| `*.sql` | silver → gold → checks |
| `2*.sql` | silver only |
| `_sample/01_bronze.sql 2*.sql` | sample bronze from bucket `source`, then silver (local test only) |

With the defaults, silver and gold are written to bucket `local` = Mac folder `lakehouse/s3-local/`.

## 4. Delete

```bash
helmfile -f kestra/helmfile.yaml.gotmpl destroy
```
