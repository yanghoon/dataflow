---
status: proposed
date: 2026-12-07
---

# 커스텀 이미지 레지스트리는 클러스터 안 zot이고, Registry Address는 `registry.localhost:5000` 하나다

커스텀 커넥터 이미지를 Local Registry Push로 배포한다. 이 방식이 Containerd Direct Import(ADR airbyte/0001 4항)를 대체한다. Harbor는 최소 4GB가 필요해 Airbyte와 함께 올릴 수 없다. 그래서 Pod 1개에 UI가 있는 zot을 쓴다. 이미지를 올리는 이름, 노드가 받는 이름, Airbyte에 등록하는 이름은 `registry.localhost:5000` 하나다. Mac에서 `*.localhost`는 설정 없이 `127.0.0.1`로 연결되고, Docker는 `localhost` 이름을 http로 받는다.

## Decision

- push와 UI: Mac `registry.localhost:5000` → kind 포트 연결 → NodePort `30500` → zot. 브라우저도 이 주소로 zot UI를 연다. Gateway 라우트는 두지 않는다.
- pull: 노드에서 `registry.localhost`는 노드 자신을 가리킨다. 그래서 노드 containerd의 `/etc/containerd/certs.d/registry.localhost:5000/hosts.toml`이 이 이름을 `http://dataflow-control-plane:30500`으로 바꾼다. `kind/create.sh`가 이 파일을 쓴다.
- 계정: `admin`(모든 권한), `puller`(`read`), 익명은 권한 없음. 비밀번호는 Secret Values File의 고정 기본값이고, helmfile `htpasswd` 함수가 해시를 만든다.
- Airbyte: `airbyte` 네임스페이스에 `puller`로 만든 `registry-pull` Secret을 두고 `global.imagePullSecrets`에 넣는다.

## Considered Options

| 후보 | 버린 이유 |
|---|---|
| Harbor | 컴포넌트 7개 이상, 최소 2 CPU / 4GB |
| distribution `registry:2` | UI가 없다 |
| Push Address `localhost:5000` + Pull Address `registry.local` | 같은 이미지에 이름이 2개라 README와 스크립트에 둘 다 적어야 한다. `registry.local`은 `/etc/hosts` 설정이 필요하다 |
| 이름을 `localhost:5000` 하나로 통일 | 동작은 같다. Airbyte에 등록하는 이름이 무엇인지 드러나지 않는다 |
| 이름을 `registry.local` 하나로 통일 | `/etc/hosts`와 Docker Desktop `insecure-registries` 설정, Docker 재시작이 필요하다 |
| push만 인증, pull 익명 | 사용자가 pull 전용 계정을 요구했다 |

## Consequences

- containerd가 http 레지스트리를 받게 하는 방법은 `hosts.toml`뿐이다. 그래서 노드 설정 1번이 필요하다.
- Pod 안에서 `registry.localhost:5000`으로 직접 접속하면 그 Pod 자신으로 간다. 이 이름은 노드 containerd만 쓴다.
- 2026-12-07 구현 확인: `admin`으로 push했다. `puller`의 push와 익명 pull은 거부되었다. Airbyte에 등록한 커넥터의 spec Pod가 `imagePullSecrets: registry-pull`로 이미지를 받았다. `global.imagePullSecrets`는 커넥터 Pod에 전달된다.
- 2026-12-07 `registry.localhost:5000` 확인: Docker 설정을 바꾸지 않고 Mac에서 login과 push가 되었다. 노드 `crictl pull`은 `puller` 계정으로 되고 익명은 거부되었다. 브라우저에서 zot UI가 열렸다.
- htpasswd 해시는 sync할 때마다 salt가 바뀌므로 `registry` release는 sync할 때마다 다시 시작한다.
