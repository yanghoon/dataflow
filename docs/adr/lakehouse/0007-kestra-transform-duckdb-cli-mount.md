---
status: accepted
date: 2026-11-29
---

# Kestra에서도 Lakehouse 변환을 돌려요. 공식 이미지에 DuckDB CLI와 확장을 마운트하고, Process 실행기로 `run.sh`를 실행해요

`pipeline/<system_type>/*.sql`(silver → gold → 검사)은 지금 GitHub Actions(ADR-0006)에서 돌아요. 같은 SQL을 Kestra에서도 돌리려고 해요.
조건은 네 가지예요.

- 로컬은 docker compose로 시험하고, 운영은 나중에 k8s(Helm)로 배포해요.
- 운영 환경은 에어갭이에요.
- SQL, `run.sh`, `ui.sh`는 Actions와 함께 쓰기 때문에 구조를 바꾸지 않아요.
- Kestra 공식 이미지를 그대로 쓰고, 설정 값을 바꿀 때 재시작하지 않아요.

## 1. Kestra의 구조

Kestra는 작업을 정해진 순서와 시간에 실행하는 도구예요. 작업 내용은 **flow**라는 YAML 파일에 적어요. Kestra는 flow를 자기 DB에 저장해 두고, 그 내용대로 task를 실행해요.

Kestra 안에는 역할이 여럿 있어요. 화면과 API를 맡는 webserver, 실행 순서를 정하는 executor, 실제로 task를 돌리는 **worker**가 있어요. 역할을 띄우는 방식은 두 가지예요.

- **standalone**: 모든 역할이 컨테이너 하나에서 돌아요. 로컬 compose(`server local`)와 Helm 차트 기본값이 이 방식이에요.
- **역할별 분리**: k8s에서 역할마다 파드를 따로 띄워요. 그래서 worker 수만 따로 늘릴 수 있어요.

## 2. worker에 필요한 것

변환은 worker가 `pipeline/run.sh`를 실행하는 일이에요. 그래서 worker 안에 세 가지가 있어야 해요.

- DuckDB CLI와 확장(`httpfs`, `postgres`)
- SQL 파일(`lakehouse/`)
- 설정 값(S3 주소, PG 비밀번호 등)

## 3. DuckDB를 넣는 방법

지금 SQL은 DuckDB CLI에만 있는 기능을 써요. 파일 첫 줄의 `.read`, `_init/*.sql`의 `getenv()`, `run.sh`가 붙이는 `-cmd ".read <INIT_FILES>"`예요. 그런데 Kestra 공식 이미지에는 DuckDB CLI, Python `duckdb` 패키지, dbt가 모두 없어요(직접 확인했어요).

그래서 여섯 가지 방법을 시험했어요. 시험 환경은 Docker Desktop, Kestra v2.0.9, DuckDB 2.0.0, `jaffle_shop`(2026-11-27~28)이에요.

| 방법 | 공식 이미지 그대로 | 지금 SQL 그대로 | 시험 결과 |
|---|---|---|---|
| **공식 이미지 + CLI·확장 마운트 + Process(채택)** | 예 | 예 | 통과. 망을 끊어도 확장 `LOAD` 통과 |
| CLI를 넣은 이미지 빌드 + Process | 아니오 | 예 | 통과(약 6초) |
| Python `duckdb` 실행기 | 아니오(`pip`) | 실행기가 SQL을 바꿔서 실행 | 통과(약 7초) |
| DuckDB JDBC 플러그인 | 예 | 아니오 | 실패 |
| `DbtCLI` + dbt-duckdb | 아니오(`pip` 또는 이미지) | 아니오(다시 작성) | 작은 모델 하나만 통과 |
| Docker 실행기(실행마다 DuckDB 컨테이너) | 예 | 예 | 시험하지 않음 |

두 조건(공식 이미지 그대로, 지금 SQL 그대로)을 모두 만족하는 방법은 마운트 방식뿐이었어요. Docker 실행기도 두 조건을 만족하지만, 엔진 소켓이 필요해서 k8s에 맞지 않아요.

그래서 DuckDB CLI와 확장만 `dist/` 폴더에 받아 두고, 그 폴더를 컨테이너에 붙여요. `duckdb-init` 컨테이너가 `kestra/docker/duckdb/init.sh`로 `dist/`를 채워요. `dist/`에 파일이 이미 있으면 `init.sh`는 다시 받지 않아요. 그래서 에어갭에서는 `dist/`(약 130MB)를 옮겨 두기만 하면 돼요.

### Considered Options

- **DuckDB JDBC 플러그인(`io.kestra.plugin.jdbc.duckdb.Query`/`Queries`, 플러그인 3.0.4)**: 공식 플러그인이라 이미지를 바꿀 필요가 없어요. 하지만 지금 SQL은 네 가지 이유로 돌지 않았어요.
  - `getenv()`가 없어요(`Scalar Function with name getenv does not exist`). 이 함수는 CLI에만 있어요.
  - `.read` 줄에서 `Parser Error`가 나요.
  - 플러그인 안의 DuckDB가 v1.5.6이라 CLI(2.0.0)와 버전이 달라요.
  - 상대 경로가 실행마다 바뀌는 임시 폴더를 기준으로 풀려요.

  이 플러그인을 쓰려면 변수를 넘기는 방식과 파일 구조를 모두 바꿔야 해요. 에어갭에서는 v1.5.6용 확장도 따로 넣어야 해요.
- **`DbtCLI` + dbt-duckdb(1.11.1)**: Process 실행기를 쓰면 잘 돌아요. 하지만 `.read`를 쓸 수 없어서 `_init`의 macro와 `_catalog`의 table macro를 dbt 형식으로 다시 써야 해요. 시험에서는 `on-run-start`의 `SET VARIABLE` 값이 모델에서 NULL이었어요. 변환 구조를 바꾸는 결정이라 별도 ADR로 다뤄요.
- **Python `duckdb` 실행기**: `run.py`가 `.read`를 펼치고 `getenv('X')`를 값 문자열로 바꾸면 통과했어요. 하지만 직접 관리할 실행기 코드가 생기고, 끝날 때 `nanobind leaked` 경고가 나와요. CLI보다 나은 점이 없어요.
- **CLI를 넣은 이미지 빌드**: 동작은 채택안과 같아요. 하지만 Kestra를 올릴 때마다 이미지를 다시 빌드하고, 에어갭에 이미지를 옮겨야 해요.
- **Docker 실행기**: Kestra 컨테이너에 엔진 소켓을 붙이고, 작업 폴더를 호스트와 같은 경로로 맞춰야 해요. k8s 노드에는 Docker 소켓이 없고, dind를 쓰려면 privileged 권한이 필요해요.

## 4. 설정 값을 넣는 방법

설정 값은 Kestra 안의 설정 파일 하나에 모아요. 이런 파일을 **Namespace 파일**이라고 해요. 위치는 `dataflow.transform` › `config/lakehouse.env`예요.

Kestra는 실행할 때마다 이 파일을 task 폴더에 복사해요(`namespaceFiles.include`). 그런데 `run.sh`는 복사된 파일의 위치를 몰라요. 그래서 flow가 그 위치를 `ENV_FILE`로 알려 줘요.

`ENV_FILE`은 필수가 아니에요. 값이 없으면 `run.sh`와 `ui.sh`는 스크립트 옆의 `.env`(`pipeline/.env`)를 읽어요. 상대 경로를 주면 호출한 폴더를 기준으로 풀어요. 그래서 다른 폴더에서도 `ENV_FILE=my.env lakehouse/pipeline/run.sh …`처럼 실행할 수 있어요. 파일이 없으면 `_init` 기본값으로 돌아요.

이 방법을 고른 이유는 재시작이 필요 없어서예요. Kestra OSS의 `secret()`은 서버가 시작할 때 `SECRET_` 환경 변수를 읽어요. 그래서 값을 바꾸면 모든 서버를 다시 시작해야 해요. Namespace 파일은 고치면 다음 실행부터 바로 쓰여요. compose에서 재시작 없이 파일 내용을 바꿔 가며 시험했어요(2026-11-29). 파일이 없을 때, 기본값과 같은 값일 때, 일부러 틀린 `INIT_FILES`를 넣었을 때 모두 예상대로 동작했어요. Namespace 파일에 틀린 값을 두고 `env` 입력에 맞는 값을 주면, `env` 입력이 이겨서 SUCCESS였어요.

> **WARNING:** `config/lakehouse.env`를 Git에 올리지 않는다. 이 파일에는 비밀 값이 들어 있다.

> **NOTE:** Namespace 파일의 값은 실행 로그에서 가려지지 않는다. UI에 들어올 수 있는 사람은 누구나 이 파일을 읽을 수 있다.

## 5. 결정

- Kestra 공식 이미지(`kestra/kestra:v2.0.9`)에 `dist/`를 붙여요.
- flow는 `shell.Commands`와 `taskRunner: Process`로 `pipeline/run.sh`를 실행해요.
- 설정 값은 Namespace 파일에 두고, 그 위치를 `ENV_FILE`로 넘겨요.
- SQL 경로는 compose와 k8s 모두 `/git/current/lakehouse`로 맞춰요.
- Actions와 Kestra는 같은 `run.sh`를 실행하는 두 도구로 함께 둬요. ADR-0006은 바꾸지 않아요.
## 6. 실행 환경별 구성

### 로컬 compose(확정)

| 대상 | 넣는 방법 |
|---|---|
| `dist/` | 호스트 폴더 `kestra/docker/duckdb/dist/`를 붙여요(`bin` → `/opt/duckdb`, `extensions` → `/root/.duckdb/extensions`) |
| SQL | 호스트 폴더 `../../lakehouse`를 붙여요 |
| flow | 파일 감시(`micronaut.io.watch`)로 `kestra/flows`를 읽어요. 파일을 저장하면 commit 없이 바로 반영돼요 |
| 설정 값 | Namespace 파일 |

### k8s(잠정안)

디스크 파일이 필요한 역할은 worker뿐이에요. Helm 차트 2.0.13은 설정 자리를 두 가지 줘요. `common.*`는 모든 역할에 붙이고, `deployments.worker.*`는 worker에만 붙여요. standalone에서는 파드가 하나라서 어느 쪽에 넣어도 결과가 같아요.

| 대상 | 넣는 방법(잠정) |
|---|---|
| `dist/` | PVC나 initContainer로 넣어요. initContainer를 쓰면 `dist/`를 담은 이미지를 사내 레지스트리에 올려요 |
| SQL | git-sync 사이드카(`registry.k8s.io/git-sync/git-sync:v4.x`)가 저장소를 받아 `emptyDir`에 넣어요. worker는 `/git/current/lakehouse`를 읽어요 |
| flow | 정하지 않았어요. 후보는 Git 플러그인 `SyncFlows`예요. 동기화 flow 하나가 정해진 시간마다 Git의 YAML을 Kestra에 넣어요 |
| 설정 값 | Namespace 파일(compose와 같아요) |

git-sync는 Kubernetes 쪽 도구예요. Kestra 기능이 아니에요. SQL을 Kestra 기능으로 받으려면 `SyncNamespaceFiles`나 flow 첫 task의 `git.Clone`도 쓸 수 있어요. 이 방법을 쓰면 사이드카가 필요 없어요.

`s3-local`은 파드가 다시 뜰 때 사라져요. 그래서 k8s에서는 `DATA_ROOT`를 S3로 둬요.

> **NOTE:** k8s 구성은 하나도 시험하지 않았다. Helm 키 이름은 차트에서 확인했다. `SyncFlows`, `SyncNamespaceFiles`, git-sync 이미지 버전은 v2.0.9에서 확인하지 않았다.

### flow를 관리하는 방법

원본을 어디에 두느냐에 따라 두 가지로 나뉘어요.

- **UI 관리**: Kestra가 원본이에요. 화면에서 고치면 바로 쓰여요. 하지만 Git에 남지 않아서 저장소 파일과 내용이 달라질 수 있어요.
- **Git 관리**: Git 저장소가 원본이에요. 동기화 flow 하나만 UI에서 만들고, 그다음부터는 `main`에 병합하면 반영돼요. UI에서 고친 내용은 다음 동기화 때 덮여요.

로컬에서 `SyncFlows`를 쓰면 commit한 내용만 들어가요. 게다가 이 폴더는 git worktree라서 원래 저장소의 `.git`까지 붙여야 해요. 그래서 로컬은 파일 감시를 써요.

## 7. 환경 변수

로컬은 `run.sh` 옆의 `.env`를 읽어요. Kestra는 `ENV_FILE`이 가리키는 Namespace 파일을 읽어요. 같은 키가 있으면 셸 값이 이겨요(`run.sh`의 `load_env`). 그래서 Kestra에서는 `env` 입력 줄이 Namespace 파일 값을 이겨요. `_sample/`에서만 쓰는 값은 적지 않아요.

표는 네 묶음 순서로 적어요.

- 로컬·Kestra 공통 값: `DATA_ROOT`부터 `DAYS`까지예요. 로컬과 Kestra에서 값이 다를 수 있어요.
- Kestra 전용 값: `ENV_FILE`부터 `PIPELINE_ENV`까지예요. 로컬에서는 주지 않아요.
- S3 값: `S3_*`예요. `INIT_FILES`에 `pipeline/_init/s3.sql`이 있을 때만 읽어요. 기본값은 이 파일에 있어요.
- PG 값: `PG_*`예요. `INIT_FILES`에 `pipeline/_init/pg.sql`이 있을 때만 읽어요. 기본값은 이 파일에 있어요. `PGCONNECT_TIMEOUT`만 `PG_` 패턴이 아니에요. DuckDB `postgres` 확장 안의 libpq가 이 값을 직접 읽어서, 이름을 바꾸지 않아요.

| 환경 변수 | 기본값 | 로컬 위치 | Kestra 위치 |
|---|---|---|---|
| `DATA_ROOT` | `s3-local` | `.env` | flow `env` 입력 |
| `INIT_FILES` | `pipeline/_init/base.sql` | `.env` | flow `env` 입력 |
| `START_DAY` | `2019-09-12` | `.env` | Namespace 파일 |
| `DAYS` | `3` | `.env` | Namespace 파일 |
| `ENV_FILE` | 스크립트 옆의 `.env` | 주지 않아도 돼요 | 공통 flow 명령(복사된 Namespace 파일 경로) |
| `PATH` | 컨테이너 기본값 | 주지 않아요 | 공통 flow task `env:`(`/opt/duckdb`를 먼저) |
| `SYSTEM_TYPE`, `FILES`, `PIPELINE_ENV` | flow 입력값 | 쓰지 않아요 | 공통 flow task `env:` |
| `S3_ENDPOINT` | 없음 | `.env` | Namespace 파일 |
| `S3_ACCESS_KEY_ID` | 없음 | `.env` | Namespace 파일(비밀 값) |
| `S3_SECRET_KEY_ID` | 없음 | `.env` | Namespace 파일(비밀 값) |
| `S3_REGION` | `us-east-1` | `.env` | Namespace 파일 |
| `S3_URL_STYLE` | `path` | `.env` | Namespace 파일 |
| `S3_USE_SSL` | `true` | `.env` | Namespace 파일 |
| `PG_HOST` | `127.0.0.1` | `.env` | Namespace 파일 |
| `PG_PORT` | `5432` | `.env` | Namespace 파일 |
| `PG_DATABASE` | `gold` | `.env` | Namespace 파일 |
| `PG_USER` | `writer` | `.env` | Namespace 파일 |
| `PG_PASSWORD` | 없음 | `.env` | Namespace 파일(비밀 값) |
| `PGCONNECT_TIMEOUT` | 없음(제한 없음) | `.env` | Namespace 파일 |

### 값을 바꾸는 곳

같은 키가 여러 곳에 있으면, 로컬은 셸 값이 이겨요. Actions와 Kestra는 `env` 줄(호출 파일 `with.env`, System Type flow `inputs.env`)이 이겨요. 어디에서 바꾸든 다음 실행부터 쓰여요. 재시작은 필요 없어요.

| 묶음 | 환경 변수 | 로컬 | Actions | Kestra |
|---|---|---|---|---|
| 공통 | `DATA_ROOT`, `INIT_FILES` | `.env` 또는 셸 | 호출 파일 `lakehouse-<system_type>.yml`의 `with.env` | System Type flow `main_dataflow.transform.<system_type>.yml`의 Subflow `inputs.env` |
| 공통 | `START_DAY`, `DAYS` | `.env` 또는 셸 | 호출 파일의 `with.env` | Namespace 파일 |
| Kestra | `FILES` | 쓰지 않아요(파일은 `run.sh` 인자로 줘요) | Run workflow 화면의 `files` | Execute 화면의 `files` |
| Kestra | `ENV_FILE`, `PATH`, `SYSTEM_TYPE`, `PIPELINE_ENV` | 쓰지 않아요 | 바꾸지 않아요(`_lakehouse-pipeline.yml`의 `jobs.run.env`에 고정) | 바꾸지 않아요(공통 flow `main_dataflow.transform.pipeline.yml`에 고정) |
| S3 | `S3_ENDPOINT`, `S3_REGION`, `S3_URL_STYLE`, `S3_USE_SSL` | `.env` 또는 셸 | gh 저장소 변수 | Namespace 파일 |
| S3 | `S3_ACCESS_KEY_ID`, `S3_SECRET_KEY_ID` | `.env` 또는 셸 | gh 저장소 시크릿 | Namespace 파일 |
| PG | `PG_HOST`, `PG_PORT`, `PG_DATABASE`, `PG_USER` | `.env` 또는 셸 | gh 저장소 변수 | Namespace 파일 |
| PG | `PG_PASSWORD` | `.env` 또는 셸 | gh 저장소 시크릿 | Namespace 파일 |
| PG | `PGCONNECT_TIMEOUT` | `.env` 또는 셸 | 호출 파일의 `with.env` | Namespace 파일 |

> **NOTE:** Actions에서 `START_DAY`, `DAYS`, `PGCONNECT_TIMEOUT`을 gh 변수로 바꾸려면 `jobs.run.env`에 줄을 더해야 한다. 지금은 그 줄이 없다.

## Consequences

- 파일 구조는 아래와 같아요. 도구마다 `<도구>/docker`(실행 환경)와 `<도구>/flows/<용도>`(작업 정의)로 나누는 것을 표준으로 삼아요. 기존 `kestra/ingest/`는 아직 옮기지 않아요.

  ```
  kestra/
  ├─ docker/                compose.yaml(duckdb-init + kestra :18080)
  │  └─ duckdb/             init.sh, README.md, dist/(Git 제외: bin/duckdb, extensions/v<버전>/linux_<아키텍처>/)
  └─ flows/transform/       main_dataflow.transform.pipeline.yml(공통), main_dataflow.transform.<system_type>.yml, lakehouse.env.example
  ```

- flow 구조는 Actions와 같아요. System Type flow는 `Subflow`로 공통 flow `pipeline`을 불러요. 공통 flow가 받는 입력은 `system_type`, `files`, `env`(`KEY=VALUE` 줄)예요.
- `concurrency`는 `limit: 1`, `QUEUE`예요. 동시에 3번 실행하면 하나씩 차례로 돌았어요. Actions와 달리 기다리는 실행 수에 제한이 없어요.
- Kestra 셸 task의 기본 셸은 `sh`라서 `pipefail`이 없어요. 그래서 `interpreter: ["/bin/bash", "-c"]`를 지정해요.
- flow YAML은 Pebble 템플릿이에요. 셸 명령이나 주석에 `{#`를 쓰면 `Unclosed comment` 오류로 실패해요(예: `${#arr[@]}`). 배열이 비었는지는 `[ -z "${files[*]-}" ]`로 확인해요.
- 확장은 컨테이너 사용자의 `$HOME/.duckdb/extensions`에서 읽어요. compose는 `root`로 실행하므로 `/root/.duckdb/extensions`에 붙여요. 다른 사용자로 실행하면 그 사용자의 `$HOME`에 맞춰 붙여요.
- 에어갭에서 `dist/` 없이 `up`하면 `duckdb-init`이 실패하고 `kestra`도 시작하지 않아요(`depends_on: service_completed_successfully`). 의도한 동작이에요.
- DuckDB 버전을 바꾸면 CLI와 확장을 그 버전용으로 다시 받아요. JDBC 플러그인과 달리 Kestra 플러그인 버전이 DuckDB 버전을 정하지 않아요.
- 메타DB는 H2(`server local`)예요. 로컬 시험용이에요.
- `jaffle_shop`을 compose에서 Namespace 파일 방식으로 실행해 SUCCESS를 확인했어요(2026-11-29).
- 시험하지 않은 것: S3에 쓰기, gold PG(`pg.sql`), k8s(Helm, git-sync, `SyncFlows`), Podman, `ui.sh` 실행, Actions 다시 실행.
