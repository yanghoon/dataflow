---
status: proposed
date: 2026-12-07
---

# Local Cluster는 kind + helmfile로 만들고, 원본 차트와 추가 리소스를 폴더 하나에 둔다

Airbyte를 시작으로 Kestra 같은 Component Group을 로컬 Docker 한 대에 올린다. 컴포넌트는 서로 독립적으로 설치하고 지울 수 있어야 하고, 차트 버전과 설정은 Git에 남아야 한다. 그래서 abctl 대신 kind 클러스터 `dataflow`를 직접 만들고, 설치는 helmfile로 묶는다. 각 컴포넌트 폴더에는 원본 차트에 넘길 `values.yaml`과, 차트에 없는 리소스를 담은 `manifests/`(Kustomize)를 둔다.

## Decision

- **클러스터**: kind 노드 1개. 포트는 `127.0.0.1`에만 연다(`80→30080` Gateway, `5000→30500` 레지스트리).
- **그룹**: `gitops/<group>/helmfile.yaml`로 나눈다. 루트 `gitops/helmfile.yaml`의 `helmfiles:` 순서가 그룹 순서다.
  - `common`: Gateway(ADR 0002), CNPG 오퍼레이터, S3(versitygw), 레지스트리(ADR 0003). 4개는 서로 의존하지 않는다.
  - `airbyte`: `airbyte-db`(CNPG `cluster` 차트), `registry-pull`(pull Secret), `airbyte`(`airbyte-v2/airbyte`). `needs: [airbyte-db, registry-pull]`. `s3`는 다른 helmfile에 있으므로 `needs`에 넣지 않는다. 루트 `helmfiles:` 순서(common → airbyte)가 S3를 먼저 설치한다.
  - `kestra`(향후): 같은 형태로 추가한다.
- **라우트**: HTTPRoute는 `manifests/route/`에 두고 별도 release로 설치한다. Gateway가 없어도 본체는 설치된다.
- **환경값**: `environments/local.yaml`(커밋)에 `storageClass` 등 환경마다 다른 값만 둔다. 비밀값은 Secret Values File `environments/local.secret.yaml`(Git 제외, `gen-secret.sh`가 생성)에 둔다. helmfile이 두 파일을 자동으로 읽는다.
- **helmfile 값이 필요한 매니페스트**: Kustomize는 helmfile 값을 읽지 못한다. 그래서 Secret처럼 비밀값이 들어가는 매니페스트는 `charts/raw`(매니페스트를 그대로 렌더링하는 로컬 차트)로 설치한다. 원본 차트를 감싸지 않는다.
- **Airbyte DB**: CNPG `Database` CR로 `temporal`, `temporal_visibility`를 미리 만든다. Airbyte 사용자에게 CREATEDB 권한을 주지 않는다. Temporal에는 `SKIP_DB_CREATE=true`를 준다. DB 비밀번호는 CNPG가 만드는 Secret `airbyte-db-app`을 Airbyte와 Temporal이 직접 읽는다(Secret Values File에 두지 않는다). helm `--wait`는 `Cluster` CR을 기다리지 않으므로, `postsync` hook이 `Cluster`와 `Database`가 준비될 때까지 기다린다.
- **S3**: versitygw(posix)를 PVC에 둔다. 버킷은 `postsync` Job이 만든다. 클라이언트는 path-style로 접속한다. S3는 Common Component이며 다른 컨텍스트(lakehouse 등)에 쓰도록 강제하지 않는다.
- **자원**: Airbyte 저사양 모드, Connector Builder 끔, 커넥터 Pod 동시 1개(`workloadLauncher.parallelism`). worker 슬롯 수는 차트 기본값을 둔다. Docker 메모리 8GB 이상을 권장한다.

## Considered Options

| 항목 | 고른 것 | 버린 것과 이유 |
|---|---|---|
| 클러스터 생성 | kind 직접 | abctl: 차트 values와 클러스터 설정을 바꿀 수 있는 범위가 좁다 |
| 설치 도구 | helmfile(`needs`로 의존 순서) | install.sh: 의존을 사람이 기억해야 한다. skaffold: 개발 루프용이라 인프라 설치에는 개념이 많다. Argo CD: Pod 5개 이상, 메모리 0.5~1GB 추가 |
| 폴더 형태 | 원본 차트 + `values.yaml` + `manifests/` | wrapper chart(`Chart.yaml` dependencies): 원본 차트를 감싸는 층이 하나 더 생긴다. Kustomize `helmCharts:`: Helm release가 남지 않고 helm hook이 일반 리소스로 바뀐다 |
| 비밀값 | Git 제외 값 파일 | 평문 커밋, SOPS, Sealed Secrets: 로컬 용도에 비해 노출 또는 도구가 늘어난다 |
| S3 저장 위치 | PVC(`storageClass` 선택 가능) | Mac 폴더 hostPath: 클러스터가 저장소 경로에 묶이고 `storageClass`를 쓸 수 없다 |
| DB 생성 | `Database` CR | CREATEDB 권한: Airbyte 사용자 권한이 커진다. `postInitApplicationSQL`: 처음 1번만 실행된다 |

## Consequences

- 범위 밖: 사내 프록시, 에어갭 이미지 미러링, 커넥터 자동 등록. 커넥터는 Airbyte 화면에서 등록한다(ADR airbyte/0006).
- Secret Values File을 지우면 비밀값이 새로 만들어져, Airbyte 화면에 저장한 S3 키와 맞지 않는다.
- 차트 버전(2026-12-06 확인): `airbyte-v2/airbyte` 2.6.0, `cloudnative-pg` 0.29.2, `cnpg/cluster` 0.9.0, versitygw 0.4.13(이미지 `latest` 기본값을 고정), kind v0.33.0.
- 2026-12-07 구현 확인(kind v0.33.0, helm v4.3.2, helmfile 1.8.7, Docker 메모리 7.7GiB):
  - 빈 클러스터에서 `kind/create.sh` → `helmfile sync`로 release 11개가 설치되었다.
  - Airbyte `global.storage.type: minio` + 외부 endpoint `http://s3.s3.svc.cluster.local:7070`가 동작한다. job 로그가 버킷 `airbyte`에 저장되었다.
  - helmfile 사이의 `needs`는 쓰지 않는다. 그룹 순서는 루트 `helmfiles:` 순서로 정한다.
  - 메모리: 설치 직후 커넥터 spec job 1개를 실행한 뒤 kind 노드 컨테이너 5.4GiB(`docker stats`). 추정치 4.8GB보다 크다.
  - `worker.maxCheckWorkers: "1"`로 두면 커넥터 등록(spec job)이 처음 1번만 되고, 2번째부터 Temporal workflow가 멈춘다. 2로 두면 5번 연속 등록이 4초씩 걸려 모두 되었다. 그래서 worker 슬롯은 줄이지 않는다.
  - Airbyte 차트는 ConfigMap이 바뀌어도 Pod를 다시 시작하지 않는다. `global.airbyteUrl` 같은 값을 바꾼 뒤에는 `kubectl -n airbyte rollout restart deploy`가 필요하다.
  - 차트 2.6.0은 워크로드 런처의 check/discover/sidecar 요청값과 병렬 수를 자체 env로 만든다. 같은 env를 `env_vars`에 다시 넣으면 설치가 실패하므로 `global.workloads.resources`와 `workloadLauncher.parallelism`으로 준다.
