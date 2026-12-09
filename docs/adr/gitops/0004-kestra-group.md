---
status: proposed
date: 2026-12-08
---

# Kestra는 `common`에만 의존하는 독립 그룹이다. SQL과 흐름은 마운트하지 않고 Kestra에 올린다

Component Group `kestra`는 Kestra를 helm으로 설치한다. 설치가 끝나면 Lakehouse 변환(ADR lakehouse/0007)을 바로 실행할 수 있어야 한다. 그러려면 DuckDB, SQL, 흐름이 Kestra 안에 있어야 한다. 이 그룹은 Local Cluster에서 먼저 동작하고, 같은 구성이 원격 클러스터(에어갭 포함)에서도 동작해야 한다. 그래서 Mac 폴더를 쓰지 않는다. SQL과 흐름은 Kestra 공식 CI/CD 패턴대로 Kestra API로 올리고, DuckDB는 이미지로 넣는다.

이 ADR은 ADR lakehouse/0007 6절의 "k8s(잠정안)"를 클러스터에서 대체한다. ADR lakehouse/0007은 바꾸지 않는다.

## Decision

### 경계

- `kestra` 그룹은 `common` 그룹(S3, CNPG 오퍼레이터, Gateway, 레지스트리)에만 의존한다. namespace는 `kestra`다. S3는 기본값일 뿐이고, 다른 S3로 바꿀 수 있다(아래 "S3 연결").
- `kestra` 그룹은 `airbyte` 그룹의 리소스를 쓰지 않는다. `airbyte` 그룹이 없거나 지워져도 `kestra` 그룹은 설치되고 동작한다.
- Kestra와 Airbyte가 공유하는 것은 bronze 데이터뿐이다. 경로와 형식은 ADR lakehouse/0005를 따른다(`<DATA_ROOT>/bronze/<system_type>/...`, 기본 `s3://local`). 다른 도구가 같은 경로와 형식으로 적재해도 Kestra는 그대로 처리한다.
- `kestra` 그룹은 루트 `helmfile.yaml`에 넣지 않는다. `airbyte` 그룹과 독립이므로 따로 설치한다(`helmfile -f kestra/helmfile.yaml.gotmpl sync`). `common` 그룹이 먼저 설치되어 있어야 한다.

### release

| release | 차트 | 내용 |
|---|---|---|
| `kestra-db` | `cnpg/cluster` | Kestra External Database. PostgreSQL 16. CNPG Secret `kestra-db-app`을 Kestra가 직접 읽는다 |
| `registry-pull` | `charts/raw` | namespace `kestra`의 pull Secret(`puller` 계정). `airbyte` 그룹의 Secret과 따로 둔다 |
| `kestra-s3` | `charts/raw` | Secret `kestra-secrets`(내부 저장소 키, basic-auth, `lakehouse.env`). 내부 저장소 버킷을 만드는 Job |
| `kestra` | `kestra/kestra` 2.0.9 | standalone Pod 1개. 이미지 `kestra/kestra:v2.0.9`(플러그인 전체) |
| `kestra-route` | `manifests/route` | `http://kestra.localhost`. 차트에 Gateway API 설정이 없다 |

- **메타DB**: repository와 queue는 `postgres`다. Kestra DB 사용자에게 추가 권한은 필요 없다. v2.0.9 마이그레이션에는 `CREATE EXTENSION`, `CREATE SCHEMA`가 없다.
- **S3 연결**: 두 개를 따로 설정한다. 서버, 버킷, 키가 서로 달라도 된다. `accessKey`/`secretKey`를 비우면 `common`의 `s3.accessKey`/`s3.secretKey`를 쓴다.

  | 값 | 쓰는 곳 | 기본값 |
  |---|---|---|
  | `kestra.storage` | Kestra 내부 저장소(실행 파일, Namespace 파일). 키는 Kestra 프로세스 환경 변수로만 넘긴다 | `common` S3, 버킷 `kestra` |
  | `kestra.lakehouse` | DuckDB가 읽고 쓰는 bronze, silver, gold. 키는 `config/lakehouse.env`로만 넘긴다 | `common` S3, `DATA_ROOT=s3://local` |

- **내부 저장소**: path-style로 접속한다. `kestra-s3` release의 Job이 버킷을 만든다. 버킷을 만들 권한이 없는 S3면 `kestra.storage.createBucket: false`로 두고 버킷을 미리 만든다.
- **로그인**: basic-auth 계정은 `kestra.admin`이다. 기본값 `admin@dataflow.local` / `Admin1234`는 `gitops/kestra/defaults.yaml`에 있다. Kestra 규칙(이메일, 8자 이상, 대문자·소문자·숫자)에 맞는 고정값이다.
- **값 파일**: 그룹 기본값은 `gitops/kestra/defaults.yaml`에 둔다. helmfile은 이 파일 다음에 Secret Values File을 읽으므로, 바꿀 값(`kestra.admin`, 다른 S3의 키 `kestra.storage`, `kestra.lakehouse`)만 Secret Values File에 더한다. `gen-secret.sh`와 `local.yaml`은 바꾸지 않는다.
- **Pod 수**: standalone이다. DB가 PostgreSQL이고 저장소가 S3이므로, 나중에 worker Pod를 따로 늘릴 수 있다. 데이터는 옮기지 않아도 된다.

### DuckDB

- `gitops/kestra/duckdb/Dockerfile`이 이미지를 만든다. 공식 이미지 `duckdb/duckdb:2.0.0`에서 CLI를 가져오고, 빌드할 때 확장 `httpfs`, `postgres`를 설치한다. 결과 이미지에는 `dist/`와 복사 도구만 있다.
- 사람이 `gitops/kestra/duckdb/push.sh`로 이미지를 `registry.localhost:10500/kestra/duckdb-dist:2.0.0`에 올린다(Local Registry Push). `helmfile sync`는 이미지를 만들지 않는다.
- Kestra Pod의 initContainer가 `dist/`를 emptyDir에 복사한다. Kestra는 compose와 같은 경로(`/opt/duckdb`, `/root/.duckdb/extensions`)에서 읽는다.
- 이 Dockerfile은 compose의 `kestra/docker/duckdb/init.sh`와 따로 둔다.

### SQL과 흐름

- 배포 스크립트 `gitops/kestra/deploy.sh`가 `curl`로 Kestra REST API(basic-auth)를 불러 namespace `dataflow.transform`에 세 가지를 올린다. `kestractl`은 쓰지 않는다.
  - 흐름 YAML: `gitops/kestra/flows/*.yml`(클러스터 전용)
  - SQL과 스크립트: `lakehouse/pipeline/`을 Namespace 파일로 올린다.
  - 연결 설정: Namespace 파일 `config/lakehouse.env`. `kestra-s3` release가 `kestra.lakehouse` 값으로 Secret `kestra-secrets`의 `lakehouse.env`를 만들고, 스크립트가 그 내용을 올린다(`DATA_ROOT`, `SOURCE_ROOT`, `INIT_FILES=_init/base.sql _init/s3.sql`, `S3_*`).
- `kestra-route` release의 `postsync` hook이 `deploy.sh`를 실행한다. `deploy.sh`가 `http://kestra.localhost`로 접속하므로 route가 생긴 뒤에 실행한다. 그래서 처음 설치가 끝나면 SQL과 흐름이 들어가 있다. SQL이나 흐름을 고친 뒤에는 `deploy.sh`만 다시 실행한다.
- 공통 흐름 `pipeline`은 Namespace 파일을 실행 폴더에 받고, 그 폴더에서 `run.sh`를 실행한다(`namespaceFiles.enabled`).
- System Type 흐름(`jaffle_shop.yml`)은 바꾸지 않는다. `env` 줄이 모두 주석이므로 `config/lakehouse.env` 값이 쓰인다.

### 원격 클러스터

- 이번에는 `local` 환경만 만들고 시험한다.
- `kestra` 그룹은 Mac 폴더(kind `extraMounts`, hostPath)를 쓰지 않는다.
- 환경마다 다른 값(주소, S3 연결 두 개, 레지스트리, StorageClass)은 `environments/<환경>.yaml`과 Secret Values File에만 둔다.
- `deploy.sh`는 Kestra 주소(`KESTRA_URL`)만 바꾸면 원격에서도 같게 동작한다. 계정과 `lakehouse.env`는 클러스터의 Secret `kestra-secrets`에서 읽는다. 클러스터가 Git에 접속하지 않으므로 에어갭에서도 동작한다.
- `common` 그룹의 로컬 전용 부분(Mac 폴더 버킷 `local`, `source`, `*.localhost` 레지스트리)은 이 ADR의 범위가 아니다.

## Considered Options

| 항목 | 고른 것 | 버린 것과 이유 |
|---|---|---|
| 메타DB | CNPG `kestra-db` | H2(PVC): Pod를 늘릴 수 없다. 차트 2.0.9에는 PostgreSQL이 들어 있지 않다 |
| 내부 저장소 | S3 버킷 `kestra` | PVC(`storage.type: local`): Pod를 늘릴 수 없다. `http://s3.localhost/ui`에서 파일을 볼 수 없다 |
| S3 연결 | 내부 저장소와 Lakehouse를 따로 설정 | 하나를 공유: bronze가 다른 S3(다른 키)에 있으면 내부 저장소도 그 S3에 둬야 한다. Lakehouse 키가 Kestra 프로세스에도 들어간다 |
| 버전 | v2.0.9 | v2.1.0: 변환 흐름을 시험하지 않았다. compose 스택이 v2.0.9에서 통과했다 |
| 이미지 | 전체 이미지(약 5GB) | `-no-plugins`(약 250MB) + 필요한 플러그인: S3 저장소와 셸 플러그인을 따로 넣는 설정이 생긴다 |
| DuckDB | 이미지 + initContainer | PVC + initContainer에서 `init.sh` 실행: 처음 설치 때 인터넷이 필요하다. Mac 폴더 연결: 원격에서 쓸 수 없다. 공식 `duckdb/duckdb`를 그대로 사용: 확장이 없고, distroless라 셸과 `cp`가 없다 |
| DuckDB 이미지 생성 | 사람이 `push.sh` 실행 | helmfile `presync` hook: 이미지가 없으면 Kestra Pod가 시작하지 않으므로 빠진 것을 바로 안다. hook은 sync를 실행하는 곳에 Docker를 요구한다 |
| SQL | Namespace 파일(`curl` + REST API) | `kestractl`: sync를 실행하는 곳에 설치해야 한다. `curl`은 어디에나 있다. Mac 폴더 연결: 원격에서 쓸 수 없다. git-sync, 흐름의 `git.Clone`: 클러스터가 Git에 접속하고 토큰이 필요하다. SQL 이미지: SQL을 고칠 때마다 이미지를 만들고 재시작한다. ConfigMap(helmfile): 동작하지만 Kestra 공식 패턴이 아니다 |
| 흐름 | Namespace 파일과 같은 스크립트 | 파일 감시: 원격에서 쓸 수 없다. `SyncFlows`: Git 접속이 필요하다 |
| 흐름 파일 | `gitops/kestra/flows/`에 따로 둔다 | compose와 한 파일을 공유: 한쪽을 고치면 다른 쪽이 깨진다 |

Kestra 공식 문서(kestra.io/docs/version-control-cicd)는 운영 배포 방법을 하나로 정하지 않는다. 후보는 CI/CD(`kestractl`, GitHub Actions `deploy-flows`/`deploy-namespace-files`, Terraform), Git 동기화(`SyncFlows`, `SyncNamespaceFiles`), UI 편집 후 Git 저장(`PushFlows`)이다. 모든 후보가 SQL과 스크립트를 Namespace 파일로 다룬다. 이 ADR은 CI/CD 방식을 골랐다. 나중에 GitHub Actions로 옮겨도 Namespace 파일 구조는 같다.

## Consequences

- compose 스택(`kestra/docker`, `kestra/flows/transform`)은 바꾸지 않는다. compose는 폴더를 마운트하고, gitops는 `deploy.sh`로 namespace에 올린다. 두 쪽은 파일을 공유하지 않는다. System Type을 더하면 두 쪽에 각각 흐름을 더한다.
- Namespace 파일의 값은 실행 로그에서 가려지지 않는다. Kestra 화면에 들어올 수 있는 사람은 모두 `config/lakehouse.env`의 Lakehouse S3 키를 읽는다(ADR lakehouse/0007과 같다). 내부 저장소 키는 이 파일에 없다.
- Kestra 화면에서 바꾼 basic-auth 비밀번호는 다음 Pod 재시작 때 설정값으로 돌아간다. 차트가 설정(ConfigMap)이 바뀌면 Pod를 다시 시작하고, Kestra가 시작할 때 설정의 계정을 DB에 저장하기 때문이다.
- 로컬 클러스터 기본값에서 버킷 `local`은 Mac 폴더 `lakehouse/s3-local/`이다. 그래서 Kestra가 쓴 silver와 gold는 Mac 폴더에서도 보인다.
- 시험 결과(2026-12-09, Local Cluster):
  - 전체 이미지에 S3 저장소 플러그인이 있다. 내부 저장소가 버킷 `kestra`에 쓴다.
  - OSS v2.0.9 REST API가 basic-auth로 동작한다(`deploy.sh`).
  - `duckdb/duckdb:2.0.0`의 CLI와 확장이 Kestra 이미지에서 실행된다.
  - `jaffle_shop`(`*.sql`): silver 52406행 → gold 2개 → 검사 `ok`.
  - `kestra.lakehouse`를 키가 다른 S3로 바꾸면, silver와 gold는 그 S3에만 써지고 내부 저장소 키는 바뀌지 않는다.
