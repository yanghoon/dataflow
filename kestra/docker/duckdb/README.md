# DuckDB CLI와 확장 준비

`init.sh`는 Kestra 변환 흐름이 쓰는 DuckDB CLI와 확장을 `dist/`에 준비한다. Kestra 공식 이미지는 바꾸지 않고, `dist/`를 마운트해 쓴다.

**상태: 로컬 compose(Docker Desktop, Kestra v2.0.9)에서 시험했다(2026-11-28). k8s와 Podman에서는 시험하지 않았다.**

## 구성

| 경로 | 내용 |
|---|---|
| `init.sh` | CLI와 확장을 받는다. 이미 있으면 받지 않는다 |
| `dist/bin/duckdb` | DuckDB CLI(Git 제외) |
| `dist/extensions/v<버전>/linux_<아키텍처>/` | 확장 파일(Git 제외). 기본은 `httpfs`, `postgres` |

| 호스트 경로 | 컨테이너 경로(`duckdb-init`, `kestra` 공통) |
|---|---|
| `dist/bin` | `/opt/duckdb` |
| `dist/extensions` | `/root/.duckdb/extensions` |

## 환경 변수

| 변수 | 기본값 |
|---|---|
| `DUCKDB_VERSION` | `2.0.0` |
| `DUCKDB_ARCH` | 컨테이너 아키텍처(`amd64` 또는 `arm64`) |
| `DUCKDB_EXTENSIONS` | `httpfs postgres` |

## 실행

1. `kestra/docker`에서 스택을 띄운다.

   ```bash
   docker compose up -d
   ```

   `duckdb-init`이 먼저 끝나고, 그다음 `kestra`가 시작한다.
2. `duckdb-init`의 결과를 확인한다.

   ```bash
   docker compose logs duckdb-init
   ```

   마지막 줄이 `확인 끝: ... LOAD 됨`이다.

`init.sh`는 다음 순서로 동작한다.

1. CLI 버전이 `DUCKDB_VERSION`과 같으면 CLI를 받지 않는다.
2. 설치된 확장은 건너뛴다. 이 확인은 망에 접속하지 않는다.
3. 모든 확장을 `LOAD`해서 확인한다.

## 에어갭

1. 인터넷이 되는 곳에서 `docker compose up duckdb-init`을 실행한다.
2. `dist/`를 압축해서 사내망으로 옮긴다(약 130MB).
3. 사내망의 `kestra/docker/duckdb/dist/`에 압축을 푼다.
4. `docker compose up -d`를 실행한다.

   `duckdb-init` 로그에 `받기`가 없고 `있음`만 있다.

> **CAUTION:** `dist/` 없이 에어갭에서 실행하면 `duckdb-init`이 실패하고, `kestra`도 시작하지 않는다. 실행하기 전에 `dist/`를 옮겨 둔다.

> **CAUTION:** 확장 경로는 컨테이너 사용자의 `$HOME` 아래다. compose는 `root`로 실행한다. 다른 사용자로 실행하면 그 사용자의 `$HOME/.duckdb/extensions`에 `dist/extensions`를 마운트한다.

> **NOTE:** DuckDB 버전을 바꾸면 확장도 그 버전 폴더에 새로 받는다. 이전 버전 폴더는 지우지 않는다.
