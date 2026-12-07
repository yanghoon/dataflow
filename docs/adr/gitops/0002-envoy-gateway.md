---
status: proposed
date: 2026-12-07
---

# Local Cluster의 진입점은 Envoy Gateway(Gateway API)이고, 공용 Gateway 1개를 NodePort로 연다

`airbyte.localhost`, `s3.localhost`를 호스트 이름으로 나눠 열어야 한다. `*.localhost`는 `/etc/hosts` 설정 없이 브라우저, curl, docker에서 `127.0.0.1`로 연결된다. ingress-nginx는 2026-03에 지원이 끝나 저장소가 보관 처리되었으므로, Gateway API 구현체를 쓴다. Envoy Gateway를 고르고, Envoy Pod가 1개만 뜨도록 공용 `Gateway` `dataflow-gw` 1개를 둔다. 각 컴포넌트는 자기 HTTPRoute로 이 Gateway에 붙는다.

## Decision

- `common/gateway/`: Envoy Gateway 컨트롤러, `GatewayClass`, `Gateway` `dataflow-gw`(HTTP 80).
- `EnvoyProxy` CR로 Envoy Service를 NodePort `30080`으로 고정한다. kind가 호스트 `127.0.0.1:80`을 이 포트에 연결한다.
- 메모리 요청을 컨트롤러 `64Mi`, Envoy `128Mi`로 낮춘다(차트 기본 `256Mi`/`512Mi`).
- Airbyte 차트 2.6.0에는 Gateway API 옵션이 없다. 그래서 Airbyte의 HTTPRoute는 `airbyte/manifests/route/`에 직접 둔다.
- 외부 호스트 이름은 Localhost Name(`<component>.localhost`)으로 한다. 레지스트리는 Gateway를 지나지 않는다(ADR 0003).
- 다른 기기(휴대폰, 다른 PC)의 브라우저 접속은 Mac에서 연 Orca 브라우저 탭을 그 기기의 Orca로 본다. 페이지는 Mac이 열므로 `*.localhost`가 그대로 동작한다. 클러스터 포트는 `127.0.0.1`에만 연다.
- 큰 업로드가 지나가는 라우트(`s3.localhost`)는 `BackendTrafficPolicy`로 요청 타임아웃을 끈다.
- 오래 걸리는 API가 지나가는 라우트(`airbyte.localhost`)도 `BackendTrafficPolicy`로 요청 타임아웃을 10분으로 늘린다. Envoy 기본값 15초에서는 커넥터 등록(spec job, 이미지를 처음 받을 때 1분 이상) 요청이 `upstream request timeout`으로 끊겼다.

## Considered Options

2026-12-06 기준. 메모리는 측정하지 않은 추정이다.

| 후보 | Pod | 메모리 | Gateway API 적합성 | 버린 이유 |
|---|---|---|---|---|
| **Envoy Gateway** | 2 | 요청 768Mi(낮출 수 있음) | v1.6.1 | 고른 것: Envoy 계열(CNCF 졸업), 표준 구현에 가깝다 |
| Traefik | 1 | ~50–100MB | v1.7 | 가장 가볍지만 사용자가 Envoy를 골랐다 |
| cloud-provider-kind | 호스트 프로세스 | 프록시당 ~40MB | v1.6.1 | macOS에서 `sudo` 프로세스를 계속 띄워야 하고, 호스트 80번 포트를 보장하지 않는다 |
| Istio | 2 | istiod 요청 2Gi | v1.6 | 7.7GB 환경에서 무겁다 |
| Cilium | 3 이상 | ~400–700MB | v1.6.1 | CNI를 바꿔야 한다 |
| NGINX Gateway Fabric, kgateway, HAProxy HUG, Contour | 1~2 | | | 이점이 Envoy Gateway보다 뚜렷하지 않거나, 적합성 보고서가 없거나 오래되었다 |

호스트 이름:

| 후보 | 버린 이유 |
|---|---|
| **`*.localhost`** | 고른 것: 브라우저(Chromium 확인), curl, Python, docker가 설정 없이 `127.0.0.1`로 연결한다 |
| `*.local` + `/etc/hosts` | 사람마다 `sudo`로 파일을 고쳐야 하고, 컴포넌트를 더할 때마다 줄을 바꿔야 한다. `.local`은 mDNS용 이름이라 조회가 늦어질 수 있다 |
| 와일드카드 DNS 서비스(`*.nip.io` 등) | 외부 DNS에 의존한다 |

다른 기기에서 접속 (2026-12-07, 휴대폰은 Tailscale로만 Mac에 연결된다):

| 후보 | 버린 이유 |
|---|---|
| **Orca 브라우저 탭** | 고른 것: 설정 없이 휴대폰에서 Airbyte 화면이 열렸다. 네트워크를 새로 열지 않는다 |
| Bonjour(mDNS)로 `*.local` 알림 | 같은 Wi-Fi 안에서만 퍼진다. Tailscale을 넘지 못해 LTE의 휴대폰에서 이름을 찾지 못했다 |
| Mac의 tailnet 이름 + 포트 중계 | 휴대폰에서 열렸다. 그러나 이름이 1개라 서비스를 포트로 나누고, http이며, 중계 프로그램이나 클러스터 재생성이 필요하다 |
| Tailscale Kubernetes Operator | 서비스마다 ts.net 이름과 HTTPS가 생긴다. tailnet 관리 화면 작업(HTTPS, 태그, OAuth client)과 프록시 Pod가 필요하다. 다른 PC에서 이미지를 push해야 할 때 다시 검토한다 |
| 클러스터 Service 대역을 tailnet에 라우팅 | http이고, 관리 화면에서 라우트 승인과 Split DNS가 필요하다 |

출처: [Gateway API 적합성 보고서](https://github.com/kubernetes-sigs/gateway-api/tree/main/conformance/reports), [ingress-nginx 지원 종료](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/), [kind ingress](https://kind.sigs.k8s.io/docs/user/ingress/).

## Consequences

- 2026-12-07 구현 확인: `EnvoyProxy`의 Service patch로 NodePort `30080`이 고정된다. 50MB 업로드가 S3 라우트를 지나간다.
- 2026-12-07 `*.localhost` 확인: `/etc/hosts` 없이 `airbyte.localhost`(브라우저 화면과 API), `s3.localhost`(서명 요청으로 버킷 목록)가 열렸다. 브라우저는 `*.localhost`를 보안 컨텍스트로 본다(`isSecureContext: true`).
- Pod 안에서 `*.localhost`는 그 Pod 자신을 가리킨다. 클러스터 안 컴포넌트는 Service 주소를 쓴다.
- 다른 PC에서 레지스트리로 이미지를 push할 수 없다. http 레지스트리는 Mac의 `registry.localhost:5000`에서만 Docker 설정 없이 동작한다.
