# Local Cluster

로컬 Docker 위에 띄우는 단일 노드 쿠버네티스 클러스터와, 그 위에 그룹 단위로 설치하는 컴포넌트의 컨텍스트.

## Language

**Local Cluster**:
로컬 Docker 위에서 도는 단일 노드 쿠버네티스 클러스터 `dataflow`.
_Avoid_: abctl 클러스터, kind 클러스터, 로컬 k8s

**Component Group**:
함께 설치하고 같은 의존 관계를 갖는 컴포넌트 묶음. `common`, `airbyte`, `kestra`가 있다.
_Avoid_: stack, module, 스택

**Common Component**:
여러 Component Group이 함께 쓰는 `common` 그룹의 컴포넌트. Gateway, DB 오퍼레이터, S3, 레지스트리가 있다.
_Avoid_: infra, shared service, 공통 인프라

**Local Registry Push**:
커스텀 커넥터 이미지를 Local Cluster 안의 레지스트리에 올려, 클러스터가 그 레지스트리에서 받아 쓰게 하는 배포 방식.
_Avoid_: Containerd Direct Import, image load, kind load

**Registry Address**:
Local Registry Push에서 이미지를 올리고, 노드가 받고, Airbyte에 등록할 때 모두 쓰는 레지스트리 이름 하나. `registry.localhost:10500`.
_Avoid_: Push Address, Pull Address(이름을 둘로 나누던 이전 방식)

**Localhost Name**:
클러스터 밖(이 Mac)에서 컴포넌트에 접속하는 `*.localhost` 이름. 설정 없이 `127.0.0.1`로 연결된다. Pod 안에서는 그 Pod 자신을 가리키므로 쓰지 않는다.
_Avoid_: `.local` 도메인, `/etc/hosts` 도메인

**Secret Values File**:
Git에 올리지 않고 로컬에서 생성하는 비밀값 파일. 설치 도구가 이 파일을 자동으로 읽는다.
_Avoid_: .env, 비밀번호 파일
