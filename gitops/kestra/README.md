# Component Group `kestra`

Kestra 2.0.9 with the Lakehouse transform (ADR gitops/0004). Needs only the `common` group.
This group is not in the root `helmfile.yaml` yet. Run the commands below from `gitops/`.

| release | content |
|---|---|
| `kestra-db` | Kestra External Database (CNPG, PostgreSQL 16). Secret `kestra-db-app` |
| `registry-pull` | pull Secret for the Registry Address (`puller` account) |
| `kestra-s3` | Secret `kestra-secrets` (S3 keys, basic-auth) and the Job that creates bucket `kestra` |
| `kestra` | standalone Pod. Repository/queue: PostgreSQL. Internal storage: S3 bucket `kestra` |
| `kestra-route` | `http://kestra.localhost`. Its postsync hook runs `deploy.sh` |

## 1. Install

```bash
docker login registry.localhost:5000 -u admin    # once
./kestra/duckdb/push.sh                          # 1. DuckDB CLI + extensions image (Local Registry Push)
helmfile -f kestra/helmfile.yaml.gotmpl sync     # 2. install; then deploy.sh uploads SQL and flows
```

> **CAUTION:** If macOS AirPlay Receiver uses port `5000`, `registry.localhost:5000` gets `403 Forbidden`. Turn off AirPlay Receiver, or push through `127.0.0.1:5000` (same registry):
> `docker login 127.0.0.1:5000 -u admin && REGISTRY=127.0.0.1:5000 ./kestra/duckdb/push.sh`

> **NOTE:** The first start pulls the full Kestra image (about 5GB). It can take more than 10 minutes.

## 2. Change SQL or flows

```bash
./kestra/deploy.sh
```

`deploy.sh` uploads to namespace `dataflow.transform`:

| source | Kestra |
|---|---|
| `kestra/flows/*.yml` | flows `pipeline`, `jaffle_shop` |
| `lakehouse/pipeline/` (no dot files) | Namespace files `pipeline/` (replaced) |
| Secret `kestra-secrets` + defaults | Namespace file `config/lakehouse.env` (`DATA_ROOT=s3://local`, `SOURCE_ROOT=s3://source`, `S3_*`) |

> **WARNING:** `config/lakehouse.env` has the S3 keys. Everyone who can log in to Kestra can read them.

## 3. Run

`http://kestra.localhost`, account `kestra.admin` in `defaults.yaml` (default `admin@dataflow.local` / `Admin1234`).
To change it, add `kestra.admin` to `environments/local.secret.yaml` and sync.

Flow `dataflow.transform.jaffle_shop`, input `files`:

| `files` | runs |
|---|---|
| `*.sql` | silver → gold → checks |
| `2*.sql` | silver only |
| `_sample/01_bronze.sql 2*.sql` | sample bronze from bucket `source`, then silver (local test only) |

Silver and gold are written to bucket `local` = Mac folder `lakehouse/s3-local/`.

## 4. Delete

```bash
helmfile -f kestra/helmfile.yaml.gotmpl destroy
```
