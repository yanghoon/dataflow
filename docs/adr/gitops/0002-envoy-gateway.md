---
status: proposed
date: 2026-12-07
---

# Local Cluster의 진입점은 Envoy Gateway(Gateway API)이고, 공용 Gateway 1개를 NodePort로 연다

`airbyte.local`, `registry.local`, `s3.local`을 호스트 이름으로 나눠 열어야 한다. ingress-nginx는 2026-03에 지원이 끝나 저장소가 보관 처리되었으므로, Gateway API 구현체를 쓴다. Envoy Gateway를 고르고, Envoy Pod가 1개만 뜨도록 공용 `Gateway` `dataflow-gw` 1개를 둔다. 각 컴포넌트는 자기 HTTPRoute로 이 Gateway에 붙는다.

## Decision

- `common/gateway/`: Envoy Gateway 컨트롤러, `GatewayClass`, `Gateway` `dataflow-gw`(HTTP 80).
- `EnvoyProxy` CR로 Envoy Service를 NodePort `30080`으로 고정한다. kind가 호스트 `127.0.0.1:80`을 이 포트에 연결한다.
- 메모리 요청을 컨트롤러 `64Mi`, Envoy `128Mi`로 낮춘다(차트 기본 `256Mi`/`512Mi`).
- Airbyte 차트 2.6.0에는 Gateway API 옵션이 없다. 그래서 Airbyte의 HTTPRoute는 `airbyte/manifests/route/`에 직접 둔다.
- 큰 업로드가 지나가는 라우트(`s3.local`)는 `BackendTrafficPolicy`로 요청 타임아웃을 끈다.
- 오래 걸리는 API가 지나가는 라우트(`airbyte.local`)도 `BackendTrafficPolicy`로 요청 타임아웃을 10분으로 늘린다. Envoy 기본값 15초에서는 커넥터 등록(spec job, 이미지를 처음 받을 때 1분 이상) 요청이 `upstream request timeout`으로 끊겼다.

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

출처: [Gateway API 적합성 보고서](https://github.com/kubernetes-sigs/gateway-api/tree/main/conformance/reports), [ingress-nginx 지원 종료](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/), [kind ingress](https://kind.sigs.k8s.io/docs/user/ingress/).

## Consequences

- 2026-12-07 구현 확인: `EnvoyProxy`의 Service patch로 NodePort `30080`이 고정되고, `127.0.0.1:80`에서 `airbyte.local`, `registry.local`, `s3.local`이 열린다. 50MB 업로드가 `s3.local`을 지나간다.
