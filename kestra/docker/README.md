# Kestra 변환 스택(로컬 compose)

이 스택은 Kestra에서 Lakehouse 변환(`lakehouse/pipeline/<system_type>/*.sql`, silver → gold → 검사)을 실행한다. Kestra 공식 이미지에 DuckDB CLI와 확장을 마운트하고, 흐름이 `pipeline/run.sh`를 실행한다. 결정과 이유는 [ADR lakehouse/0007](../../docs/adr/lakehouse/0007-kestra-transform-duckdb-cli-mount.md)에 있다.

**상태: Docker Desktop, Kestra v2.0.9, DuckDB 2.0.0에서 `jaffle_shop`을 실행해 통과했다(2026-11-29). S3 쓰기, gold PG, k8s는 시험하지 않았다.**

## 구성

| 경로 | 내용 |
|---|---|
| `compose.yaml` | `duckdb-init`(한 번 실행) + `kestra`(:18080). 수집 스택(`kestra/ingest`)과 따로 띄운다 |
| `duckdb/` | DuckDB CLI와 확장을 `dist/`에 받는다. 방법과 에어갭 절차: [duckdb/README.md](duckdb/README.md) |
| `../flows/transform/main_dataflow.transform.pipeline.yml` | 공통 흐름. 직접 실행하지 않는다 |
| `../flows/transform/main_dataflow.transform.<system_type>.yml` | System Type 흐름. 공통 흐름을 `Subflow`로 부른다 |
| `../flows/transform/lakehouse.env.example` | Namespace 파일 `config/lakehouse.env`의 키 목록(값 없음) |

| 호스트 경로 | 컨테이너 경로 |
|---|---|
| `../../lakehouse` | `/git/current/lakehouse`(k8s git-sync와 같은 경로) |
| `../flows` | `/app/flows`(파일 감시로 바로 반영) |
| `duckdb/dist/bin` | `/opt/duckdb` |
| `duckdb/dist/extensions` | `/root/.duckdb/extensions` |

> **WARNING:** `compose.yaml`의 basic-auth 값(`admin@example.com` / `Kestra1234`)을 운영에서 쓰지 않는다. 이 값은 Git에 있는 로컬 시험용 값이다.

## 실행

### 스택

1. `kestra/docker`에서 스택을 띄운다.

   ```bash
   docker compose up -d
   ```

   `duckdb-init`이 끝난 다음 `kestra`가 시작한다.
2. 브라우저에서 <http://localhost:18080>을 연다.

   Flows 목록에 `dataflow.transform` › `pipeline`, `jaffle_shop`이 있다.

### 설정 값(Namespace 파일)

설정 값이 없으면 흐름은 `_init` 기본값(로컬 디스크 `s3-local`)으로 돈다. S3나 gold PG를 쓸 때만 이 절차를 한다.

> **WARNING:** `config/lakehouse.env`에 쓴 값을 Git에 올리지 않는다. 이 파일에는 비밀 값이 들어간다.

> **NOTE:** Namespace 파일의 값은 실행 로그에서 가려지지 않는다. UI에 들어올 수 있는 사람은 누구나 이 파일을 읽을 수 있다. 흐름 로그에는 키 이름만 나온다.

1. UI에서 Namespaces › `dataflow.transform` › Files를 연다.
2. `config/lakehouse.env` 파일을 만든다.
3. `../flows/transform/lakehouse.env.example`의 내용을 붙여 넣는다.
4. 바꿀 줄만 주석을 풀고 값을 쓴다.
5. 파일을 저장한다.

   다음 실행부터 새 값을 쓴다. 재시작은 필요 없다.

`DATA_ROOT`, `INIT_FILES`는 이 파일에 쓰지 않는다. System Type 흐름의 Subflow `inputs.env`에 쓴다. 같은 키가 두 곳에 있으면 `inputs.env` 값이 이긴다.

### 변환

1. UI에서 `dataflow.transform` › `jaffle_shop`을 연다.
2. Execute를 누른다. `files`는 기본값 `*.sql`로 둔다.

   실버만 돌리려면 `files`를 `2*.sql`로 바꾼다.
3. 자식 실행 `pipeline`의 로그를 연다.

   `90_checks.sql`의 `ok` 열이 모두 `true`다.

> **CAUTION:** 로컬 디스크(`s3-local`)는 브론즈를 만들지 않는다. 처음 실행하기 전에 `lakehouse/README.md` 2~3의 샘플 만들기를 로컬에서 한 번 실행한다.

## 새 System Type

1. `../flows/transform/main_dataflow.transform.jaffle_shop.yml`을 복사한다.
2. 파일 이름, `id`, `system_type`, `env`를 바꾼다.

   파일 이름은 `main_dataflow.transform.<system_type>.yml`이다. v2.0.9 파일 감시는 파일 이름의 첫 `_` 앞을 테넌트로 읽는다.
