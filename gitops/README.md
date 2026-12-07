# Local Cluster

로컬 Docker 위의 kind 클러스터 `dataflow`에 Component Group을 helmfile로 설치한다.
용어: [GLOSSARY.md](./GLOSSARY.md). 결정 근거: `docs/adr/gitops/0001`~`0003`.

| 그룹 | release | 내용 |
|---|---|---|
| `common` | `gateway`, `gateway-config` | Envoy Gateway, 공용 Gateway `dataflow-gw` (ADR 0002) |
| | `cnpg` | CloudNativePG 오퍼레이터 |
| | `s3`, `s3-route` | versitygw(posix), 버킷 `airbyte`(PVC), `local`, `source`(Mac 폴더) |
| | `registry` | zot 레지스트리 (ADR 0003) |
| `airbyte` | `airbyte-db` | Airbyte External Database (CNPG) |
| | `registry-pull` | 레지스트리 pull Secret (`puller` 계정) |
| | `airbyte`, `airbyte-route` | Airbyte 2.6.0 |

## 1. 준비

- Docker Desktop 메모리를 8GB 이상으로 설정한다.
- 도구를 설치한다.

  ```bash
  brew install kind helm helmfile kustomize
  ```

> **CAUTION:** 호스트 포트 `80`과 `5000`을 사용한다. macOS의 AirPlay Receiver가 `5000`을 사용하면 클러스터 생성이 실패한다. 이 경우 System Settings → General → AirDrop & Handoff에서 AirPlay Receiver를 끈다.

## 2. 설치

이 폴더(`gitops/`)에서 실행한다.

```bash
./kind/create.sh                 # 1. 클러스터를 만들고 레지스트리 설정을 노드에 쓴다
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

> **NOTE:** Airbyte 차트는 설정(ConfigMap)이 바뀌어도 Pod를 다시 시작하지 않는다. `airbyte/airbyte/values.yaml.gotmpl`의 `global` 값을 바꾸고 sync한 뒤에는 `kubectl -n airbyte rollout restart deploy`를 실행한다.

> **NOTE:** `registry` release는 sync할 때마다 다시 시작한다. htpasswd 해시의 salt가 매번 바뀌기 때문이다.

### Lakehouse 버킷

버킷 `local`과 `source`는 이 Mac의 폴더다. `kind/create.sh`가 이 worktree의 `lakehouse/` 폴더를 노드에 연결하고, `s3` release가 그 폴더를 버킷으로 마운트한다(ADR lakehouse/0001).

| 버킷 | Mac 폴더 |
|---|---|
| `local` | `lakehouse/s3-local/` |
| `source` | `lakehouse/source/` |

Airbyte로 버킷 `source`의 원본을 bronze에 적재하는 방법: [guides/airbyte-s3-bronze.md](./guides/airbyte-s3-bronze.md).

> **WARNING:** 버킷 `local`, `source`에서 객체를 지우면 Mac의 파일이 지워진다. 지우기 전에 필요한 파일을 복사한다.

> **CAUTION:** 노드의 폴더 연결은 클러스터를 만들 때 정해진다. 다른 worktree의 `lakehouse/`를 쓰려면 그 worktree에서 클러스터를 다시 만든다.

> **NOTE:** Mac 폴더는 xattr을 지원하지 않는다. 그래서 versitygw는 메타데이터를 PVC의 sidecar 폴더(`/mnt/meta`)에 쓴다.

## 3. 접속

`*.localhost` 이름은 이 Mac(`127.0.0.1`)을 가리킨다. `/etc/hosts`와 Docker 설정을 바꾸지 않아도 브라우저, curl, docker에서 열린다.

| 주소 | 대상 | 계정 |
|---|---|---|
| `http://airbyte.localhost` | Airbyte | `local.secret.yaml`의 `airbyte.admin` |
| `http://s3.localhost` | S3 API (path-style) | `s3.accessKey` / `s3.secretKey` |
| `http://s3.localhost/ui` | S3 웹 화면 (버킷, 파일 목록) | `s3.accessKey` / `s3.secretKey` |
| `http://registry.localhost:5000` | zot UI, 이미지 push (Registry Address) | `registry.admin` 또는 `registry.puller` |

다른 기기(휴대폰, 다른 PC)에서는 Mac의 Orca 브라우저 탭에서 위 주소를 열고, 그 기기의 Orca로 탭을 본다. 클러스터 포트는 Mac의 `127.0.0.1`에만 열려 있다(ADR 0002).

클러스터 안 주소:

| 대상 | 주소 |
|---|---|
| S3 | `http://s3.s3.svc.cluster.local:7070` |
| Airbyte DB | `airbyte-db-rw.airbyte.svc.cluster.local:5432` (Secret `airbyte-db-app`) |
| 레지스트리 (노드 containerd만) | `registry.localhost:5000` |

> **CAUTION:** Pod 안에서 `*.localhost`는 그 Pod 자신을 가리킨다. Pod에서는 위 Service 주소를 쓴다. `registry.localhost:5000`은 노드 containerd가 이미지를 받을 때만 쓴다(`kind/create.sh`가 연결한다).

## 4. 커스텀 커넥터 이미지 배포 (Local Registry Push)

```bash
docker login registry.localhost:5000 -u admin
docker tag <image> registry.localhost:5000/airbyte/<name>:<tag>
docker push registry.localhost:5000/airbyte/<name>:<tag>
```

Airbyte에는 같은 이름으로 등록한다: `registry.localhost:5000/airbyte/<name>`, 태그 `<tag>`.
예: `airbyte/connectors/source-gerrit/deploy_local.sh`.

## 5. 삭제

```bash
./kind/delete.sh
```

> **WARNING:** 클러스터를 지우면 PVC 데이터(버킷 `airbyte`, Airbyte DB, 레지스트리 이미지)가 모두 없어진다. 버킷 `local`, `source`의 파일은 Mac 폴더에 남는다.

## 폴더 구조

```
helmfile.yaml                 그룹 순서 (helmfiles:)
kind/                         클러스터 설정, create.sh, delete.sh
environments/                 local.yaml(커밋), local.secret.yaml(Git 제외), gen-secret.sh
charts/raw/                   helmfile 값이 필요한 매니페스트(Secret)를 그대로 렌더링하는 차트
<group>/helmfile.yaml.gotmpl  그룹의 release
<group>/<component>/          values.yaml(.gotmpl), manifests/(Kustomize)
```
