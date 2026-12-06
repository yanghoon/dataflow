---
status: proposed
date: 2026-12-07
---

# 커스텀 이미지 레지스트리는 클러스터 안 zot이고, Push Address는 `localhost:5000`, Pull Address는 `registry.local`이다

커스텀 커넥터 이미지를 Local Registry Push로 배포한다. 이 방식이 Containerd Direct Import(ADR airbyte/0001 4항)를 대체한다. Harbor는 최소 4GB가 필요해 Airbyte와 함께 올릴 수 없다. 그래서 Pod 1개에 UI가 있는 zot을 쓴다. 레지스트리는 주소의 호스트 부분을 보지 않으므로, 올리는 이름과 받는 이름을 다르게 둔다. Mac은 Docker 설정 없이 `localhost:5000`으로 올리고, 클러스터와 Airbyte는 `registry.local`로 받는다.

## Decision

- push: Mac `localhost:5000` → kind 포트 연결 → NodePort `30500` → zot.
- pull: 노드 containerd의 `/etc/containerd/certs.d/registry.local/hosts.toml`이 `registry.local`을 `http://dataflow-control-plane:30500`으로 바꾼다. `kind/create.sh`가 이 파일을 쓴다.
- UI: 브라우저 `http://registry.local` → Gateway → zot.
- 계정: `admin`(모든 권한), `puller`(`read`), 익명은 권한 없음. 비밀번호는 Secret Values File의 고정 기본값이고, helmfile `htpasswd` 함수가 해시를 만든다.
- Airbyte: `airbyte` 네임스페이스에 `puller`로 만든 `registry-pull` Secret을 두고 `global.imagePullSecrets`에 넣는다.

## Considered Options

| 후보 | 버린 이유 |
|---|---|
| Harbor | 컴포넌트 7개 이상, 최소 2 CPU / 4GB |
| distribution `registry:2` | UI가 없다 |
| 이름을 `localhost:5000` 하나로 통일 | 동작은 같다. Airbyte에 등록하는 이름이 Mac 전용처럼 읽힌다 |
| 이름을 `registry.local` 하나로 통일 | Docker Desktop `insecure-registries` 설정과 재시작이 필요하고, push가 Envoy 타임아웃을 거친다 |
| push만 인증, pull 익명 | 사용자가 pull 전용 계정을 요구했다 |

## Consequences

- 같은 이미지에 이름이 2개다. 커넥터 README와 스크립트에 Push Address와 Pull Address를 함께 적는다.
- containerd가 http 레지스트리를 받게 하는 방법은 `hosts.toml`뿐이다. 그래서 어느 이름을 쓰든 노드 설정 1번이 필요하다.
- 2026-12-07 구현 확인: `admin`으로 `localhost:5000`에 push했다. `puller`의 push와 익명 pull은 거부되었다. Airbyte에 `registry.local/airbyte/source-gerrit-custom:0.0.1`을 등록하자 spec Pod가 `imagePullSecrets: registry-pull`로 이미지를 받았다. `global.imagePullSecrets`는 커넥터 Pod에 전달된다.
- htpasswd 해시는 sync할 때마다 salt가 바뀌므로 `registry` release는 sync할 때마다 다시 시작한다.
