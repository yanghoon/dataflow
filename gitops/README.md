# Local Cluster

로컬 Docker 위의 kind 클러스터 `dataflow`에 Component Group을 helmfile로 설치한다.
용어: [GLOSSARY.md](./GLOSSARY.md). 결정 근거: `docs/adr/gitops/0001`~`0003`.

| 그룹 | release | 내용 |
|---|---|---|
| `common` | `gateway`, `gateway-config` | Envoy Gateway, 공용 Gateway `dataflow-gw` (ADR 0002) |
| | `cnpg` | CloudNativePG 오퍼레이터 |
| | `s3`, `s3-route` | versitygw(posix, PVC), 버킷 `airbyte`, `local` |
| | `registry`, `registry-route` | zot 레지스트리 (ADR 0003) |
| `airbyte` | `airbyte-db` | Airbyte External Database (CNPG) |
| | `registry-pull` | `registry.local` pull Secret (`puller` 계정) |
| | `airbyte`, `airbyte-route` | Airbyte 2.6.0 |

## 1. 준비

- Docker Desktop 메모리를 8GB 이상으로 설정한다.
- 도구를 설치한다.

  ```bash
  brew install kind helm helmfile kustomize
  ```

- `/etc/hosts`에 아래 줄을 추가한다.

  ```
  127.0.0.1 airbyte.local registry.local s3.local
  ```

> **CAUTION:** 호스트 포트 `80`과 `5000`을 사용한다. macOS의 AirPlay Receiver가 `5000`을 사용하면 클러스터 생성이 실패한다. 이 경우 System Settings → General → AirDrop & Handoff에서 AirPlay Receiver를 끈다.

## 2. 설치

이 폴더(`gitops/`)에서 실행한다.

```bash
./kind/create.sh                 # 1. 클러스터를 만들고 registry.local 설정을 노드에 쓴다
./environments/gen-secret.sh     # 2. Secret Values File을 만든다 (있으면 건너뛴다)
helmfile sync                    # 3. common → airbyte 순서로 설치한다
```

그룹 하나만 설치하거나 지울 때:

```bash
helmfile -f common/helmfile.yaml.gotmpl sync
helmfile -f airbyte/helmfile.yaml.gotmpl sync
helmfile -f airbyte/helmfile.yaml.gotmpl destroy
```

> **WARNING:** `environments/gen-secret.sh --force`를 실행하거나 `local.secret.yaml`을 지우면 S3 키가 새로 만들어진다. 그러면 Airbyte 화면에 저장한 S3 목적지 키가 맞지 않는다.

> **NOTE:** `registry` release는 sync할 때마다 다시 시작한다. htpasswd 해시의 salt가 매번 바뀌기 때문이다.

## 3. 접속

| 주소 | 대상 | 계정 |
|---|---|---|
| `http://airbyte.local` | Airbyte | `local.secret.yaml`의 `airbyte.admin` |
| `http://registry.local` | zot UI | `registry.admin` 또는 `registry.puller` |
| `http://s3.local` | S3 API (path-style) | `s3.accessKey` / `s3.secretKey` |
| `localhost:5000` | 레지스트리 push (Push Address) | `registry.admin` |

클러스터 안 주소:

| 대상 | 주소 |
|---|---|
| S3 | `http://s3.s3.svc.cluster.local:7070` |
| Airbyte DB | `airbyte-db-rw.airbyte.svc.cluster.local:5432` (Secret `airbyte-db-app`) |
| 레지스트리 (Pull Address) | `registry.local` |

## 4. 커스텀 커넥터 이미지 배포 (Local Registry Push)

```bash
docker login localhost:5000 -u admin
docker tag <image> localhost:5000/airbyte/<name>:<tag>
docker push localhost:5000/airbyte/<name>:<tag>
```

Airbyte에는 Pull Address로 등록한다: `registry.local/airbyte/<name>`, 태그 `<tag>`.
예: `airbyte/connectors/source-gerrit/deploy_local.sh`.

## 5. 삭제

```bash
./kind/delete.sh
```

> **WARNING:** 클러스터를 지우면 PVC 데이터(S3 객체, Airbyte DB, 레지스트리 이미지)가 모두 없어진다.

## 폴더 구조

```
helmfile.yaml                 그룹 순서 (helmfiles:)
kind/                         클러스터 설정, create.sh, delete.sh
environments/                 local.yaml(커밋), local.secret.yaml(Git 제외), gen-secret.sh
charts/raw/                   helmfile 값이 필요한 매니페스트(Secret)를 그대로 렌더링하는 차트
<group>/helmfile.yaml.gotmpl  그룹의 release
<group>/<component>/          values.yaml(.gotmpl), manifests/(Kustomize)
```
