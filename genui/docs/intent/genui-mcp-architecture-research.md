# GenUI · MCP 아키텍처 리서치 정리

2026-12-12 · 원본: [Claude Doc](https://claude.ai/artifact/NDNU5xbk1e4RYfexsZFbTG)

## 요약

GenUI는 백엔드를 갈아엎는 변화가 아니라 **에이전트라는 새 채널을 추가하는 일**이다. 기존 MSA와 유스케이스 서비스는 그대로 두고, 에이전트용 BFF(MCP 서버)와 MCP 게이트웨이를 더한다.

- 게이트웨이는 로직 없는 프록시다. 인증, 도구 인가, 감사만 한다.
- MCP 서버는 구현이 필요한 에이전트용 BFF다. 웹 BFF와 형제 관계이며, 같은 유스케이스 서비스를 호출한다.
- 여러 서비스에 걸친 트랜잭션은 LLM이 아니라 유스케이스 서비스의 워크플로우(Saga)가 처리한다.
- 비즈니스 규칙은 원천 시스템이 강제한다. 게이트웨이의 정책 엔진은 인가만 맡는다.
- 오류는 판단은 도메인, 보강은 어댑터, 표현은 GenUI가 맡는다.
- GenUI는 흩어진 정보를 엮어 판단을 돕는 일에 강하고, 반복 정형 작업과 대량 편집에는 기존 화면이 낫다.

**근거 표기**: [공식] 표준·공식 문서 · [벤더] 제품사 자료 · [코드] 소스 직접 확인 · [설계] 대화에서 도출한 설계 판단 · [추정] 미확인

## 출발점 글과 검증 결과

검토는 외부에서 가져온 글 3편에서 시작했다. 큰 방향은 맞지만 수치와 최신 투자 소식 일부는 확인되지 않거나 과장되었다.

| 글 | 주장 요약 | 검증 결과 |
| --- | --- | --- |
| ① GenUI의 비즈니스 영향 | 화면용 API에서 에이전트용 역량(MCP)으로, UI 락인 붕괴, 인당 과금에서 사용량 과금으로, 헤드리스 기록 시스템 | 방향은 타당. "백엔드 근간을 뒤집는다"는 과장이고, 실제로는 새 채널 추가 + 보강 수준 [설계] |
| ② 구글 논문 기반 Ephemeral Dev Workbench | 도구 접근·시스템 지시·후처리 3요소, A2UI, GHES·Gerrit·Coverity·Perforce 통합 워크벤치, 사내 서비스 4종(AI Pre-Review, 빌드 실패 추적, Coverity 트리아지, 통합 검색) | 3요소 [공식]. 82.8%/92.6% 수치는 원문에서 찾지 못함. 원문은 마크다운 대비 압도적 선호, 전문가 사이트와 최소 50% 대등. "0.5초 렌더링"은 근거 없음(구글이 1분 이상 걸릴 수 있다고 밝힘). A2UI는 논문 후속이 아니라 별도 프로젝트 |
| ③ VC 투자 스타트업 | Glean, Dust, Serval, Runlayer, Ramp, Sierra, Clay, Harvey 등 | Ramp 320억·Sierra 100억·Clay 31억 달러, Cognition의 Windsurf 인수는 사실. 2026년 하반기 투자(Serval 1.5억, Runlayer 시리즈 B 등)는 미확인 |

추가 정정:

- Gerrit Draft Patchset은 2.15에서 폐지되었다. 지금은 WIP/Private change를 쓴다.
- Coverity는 현재 Black Duck 소속이다.

## GenUI 표준과 패턴

공식 표준은 부품(프로토콜) 단위로만 존재한다. "GenUI + MCP 게이트웨이 + 에이전트용 BFF"를 한 덩어리로 정의한 공식 레퍼런스 아키텍처는 없다.

| 구분 | 이름 | 정의하는 것 | 근거 |
| --- | --- | --- | --- |
| 연구 | Google「Generative UI: LLMs are Effective UI Generators」(arXiv 2604.09577, 블로그 2025.11) | Gemini 3 Pro + 도구 접근 + 시스템 지시 + 후처리. 마크다운보다 압도적 선호, 전문가 사이트와 최소 50% 대등. 생성 1분 이상 걸릴 때 있음, 가끔 부정확 | [공식] |
| 선언형 화면 | A2UI (Google, 2025.12 공개 → 1.0) | 에이전트가 JSON으로 UI 명세를 보내고 클라이언트가 자체 컴포넌트로 렌더링. React·Angular·Lit·Flutter·SwiftUI 렌더러. Atlassian, Bloomberg 등 채택 | [공식] |
| 도구 내장 UI | MCP Apps (SEP-1865, 2026-01-26 stable) | 도구가 `ui://` 리소스로 HTML UI를 제공, 샌드박스 iframe에서 실행. Anthropic·OpenAI·MCP-UI 공동 제안 | [공식] |
| 에이전트↔프론트 | AG-UI (CopilotKit 주도) | 이벤트 전송 런타임. UI 형식은 정하지 않음 | [벤더] |
| 도구 연결 | MCP (Linux Foundation AAIF) | 도구 프로토콜, 에러 형식, 인가, 보안 규칙 | [공식] |

GenUI 화면 패턴은 세 가지로 정리된다 [벤더: CopilotKit].

1. **Static(Controlled)**: 앱이 컴포넌트를 소유하고 에이전트는 고르기만 한다.
2. **Declarative**: 에이전트가 JSON 명세를 보낸다(A2UI). 기업용 기본값.
3. **Open-ended**: 에이전트가 HTML 화면 전체를 제공한다(MCP Apps, iframe). 표현력은 가장 크지만 보안 부담도 가장 크다.

## 컴포넌트 구조와 책임

GenUI 에이전트는 MCP 게이트웨이 하나만 호출한다. 게이트웨이는 점검 후 각 MCP 서버로 넘기는 프록시이고, 여러 서비스를 묶는 업무 로직은 MCP 서버 아래의 유스케이스 서비스가 처리한다 [설계, 게이트웨이 동작은 공식].

```
GenUI 에이전트 · A2UI 렌더러
        │
        ▼
MCP 게이트웨이 ── 인가 질의 ──▶ 정책 엔진
        │  토큰 교환 (passthrough 금지)
        ▼
MCP 서버 = 에이전트용 BFF      웹 BFF (형제)
        │                        │
        └──────────┬─────────────┘
                   ▼
           유스케이스 서비스 (Saga)
                   │
                   ▼
        기존 MSA · 원천 시스템 (규칙 강제)
```

웹 BFF와 MCP 서버는 같은 유스케이스 서비스를 호출하는 형제다. 비즈니스 규칙은 맨 아래 원천 시스템이 강제한다.

| 컴포넌트 | 맡는 것 | 맡지 않는 것 | 담당 |
| --- | --- | --- | --- |
| GenUI 에이전트 | 의도 파악, 조회 조합, 화면 구성 | 결제 순서, 보상 처리 | AI 플랫폼팀 |
| A2UI 렌더러 | 승인된 컴포넌트(표, Diff 뷰어, 승인 폼)만 렌더링 | 임의 코드 실행 | 프론트엔드·디자인시스템팀 |
| MCP 게이트웨이 | 인증, 도구 목록 필터링, 호출 인가, 감사 로그, 토큰 교환 | 업무 규칙 | 플랫폼팀 |
| 정책 엔진 | 누가 어떤 도구를 어떤 인자로 쓸 수 있는지 판정 | 데이터 상태 기반 판정 | 규칙: 보안·거버넌스팀 / 운영: 플랫폼팀 |
| MCP 서버 (에이전트용 BFF) | 업무 단위 도구, 입력 검증, 확인 토큰, 오류 보강(기존 조회 집계) | 새로운 업무 판단 | 서비스팀 (플랫폼팀 검토) |
| 유스케이스 서비스 | 순서 보장, 재시도, 보상(Saga), 멱등성 | 화면 | 서비스팀 |
| 기존 MSA·원천 시스템 | 각자의 불변식(재고 음수 금지, Submit 조건) | 다른 서비스 사정 | 각 서비스팀 |
| 엔티티 연결 테이블 | 커밋↔Change-Id↔CL↔결함 ID 연결, 조회·화면용 | 규칙 강제 | 데이터 엔지니어링팀 |

## 규칙의 위치: 인가와 비즈니스 규칙

게이트웨이의 정책 엔진은 "누가, 어떤 도구를, 어떤 인자로" 부를 수 있는지만 판정한다. 데이터 상태에 따른 허용·차단은 원천 시스템이 강제한다.

| 종류 | 예시 | 위치 | 근거 |
| --- | --- | --- | --- |
| 인가 | A팀은 B repo 쓰기 도구 불가, 쓰기 도구는 사람 클릭 확인 필수 | 게이트웨이 + 정책 엔진(OPA, Cedar, OpenFGA) | [공식] agentgateway, OpenFGA, AWS AgentCore 문서 |
| 비즈니스 규칙 | 치명 결함이 연결된 Change는 Submit 금지 | 원천 시스템. Gerrit Submit Requirements의 `submittableIf = label:Static-Analysis=+1`, CI 봇이 Coverity를 조회해 라벨 투표 | [공식] Gerrit 문서(Prolog 규칙은 폐지 예정) |
| 안내 | 연관 치명 결함 1건 경고 | GenUI가 엔티티 그래프를 조회해 표시 | [설계] |

비즈니스 규칙을 게이트웨이에 두면 안 되는 이유:

1. Gerrit 웹 UI, `git push`, REST로 직접 들어오면 게이트웨이를 거치지 않아 규칙이 우회된다.
2. 엔티티 그래프는 나중에 채워지는 데이터라서 판정 시점의 실제 상태와 어긋날 수 있다.
3. 도메인 규칙이 바뀔 때마다 인프라를 고쳐야 한다.

신원과 토큰 규칙 [공식: MCP Security Best Practices]:

- 클라이언트 토큰을 하위 API로 그대로 넘기는 token passthrough는 금지된다. MCP 서버는 자신에게 발급된 토큰만 받는다(`aud` 확인).
- 하위 시스템은 토큰 교환(on-behalf-of)으로 호출하고, 사용자와 에이전트를 함께 기록한다.
- Tool annotation(`readOnlyHint`, `destructiveHint`)은 힌트일 뿐 강제력이 없다. 권한은 서버와 백엔드 서비스가 강제한다.
- OWASP Agentic Top 10 ASI02(도구 오남용): 최소 권한, 고위험 행동 별도 인가, 이상 호출 모니터링, 호출 체인 감사. 핵심 원칙은 least agency.

## 이커머스 예시: 주문·결제·배송

여러 마이크로서비스를 묶는 비즈니스 로직은 주문 유스케이스 서비스의 워크플로우가 처리한다. LLM은 조회를 조합하고 화면을 그리며, 확정은 사람의 클릭으로만 일어난다.

요청 예시: "어제 본 운동화 270 사이즈, 기본 카드로 빠른 배송 주문해줘"

1. **탐색**: GenUI 에이전트가 조회 도구(`search_products`, `get_product_availability`, `get_shipping_options`)를 자유롭게 조합한다. 틀려도 피해가 없는 영역이다.
2. **초안**: `prepare_order`가 가격·쿠폰·배송비를 계산해 주문 초안과 확인 토큰을 돌려준다. 부작용은 없다.
3. **확인 화면**: GenUI가 A2UI로 "총 129,000원, 내일 도착 [결제하기]" 카드를 그린다.
4. **확정**: 사용자가 클릭하면 `place_order(draft_id, confirm_token)`이 호출된다. 게이트웨이는 도구 인가와 확인 토큰이 사람의 클릭에서 왔는지를 본다.
5. **실행**: 주문 워크플로우가 재고 예약 → 결제 승인 → 배송 생성을 순서대로 실행한다. 결제가 실패하면 재고를 반납하고, 배송 생성이 실패하면 결제를 취소한다(Saga 보상). 멱등키로 중복 주문을 막는다.
6. **추적**: `get_order_status`나 AG-UI 이벤트로 배송 추적 카드를 갱신한다.

LLM에게 서비스 호출 순서를 맡기면 안 되는 이유는 세 가지다.

- 비결정적이다. 같은 요청에도 호출 순서가 달라질 수 있다.
- 부분 실패 후 보상을 보장할 수 없다.
- 프롬프트 인젝션으로 결제 도구가 오남용될 수 있다(OWASP ASI02).

근거: 도구를 업무 단위로 묶으라는 권고는 Anthropic 도구 작성 가이드의 `schedule_event` 예시다 [공식]. MCP 도구를 Temporal 워크플로우로 구현하는 패턴은 Temporal 블로그에 있다 [벤더]. 주문 흐름 자체는 [설계]다.

## BFF와 MCP 어댑터

MCP 어댑터는 에이전트 채널을 맡는 BFF이고, 웹 BFF와 형제 관계다. 두 BFF 모두 같은 유스케이스 서비스를 호출하고, 업무 로직은 BFF가 아니라 그 아래에 둔다 [설계].

```
웹 BFF ──────┐
앱 BFF ──────┼──→ 주문 유스케이스 서비스 (Saga) ──→ 재고·결제·배송 (기존 MSA)
MCP 어댑터 ──┘
MCP 어댑터 ──→ 조회 서비스 (읽기 전용은 직접 연결 가능)
```

| 구분 | 기존 BFF | GenUI 시대 |
| --- | --- | --- |
| 읽기 | 화면마다 데이터 조립 | 줄어든다. LLM이 조회 도구를 조합한다 |
| 쓰기 | 화면 버튼마다 API | 그대로 필요하다. `place_order` 같은 업무 단위 도구로 바뀐다 |
| 기준 | 화면 모양 | 사용자가 끝내려는 일(주문, 환불, 반품) |

기존 BFF 엔드포인트를 MCP로 1:1 변환(OpenAPI → MCP)하면 `getHomePageData` 같은 화면 모양 도구가 생긴다. PoC는 변환으로 시작하고, 자주 쓰는 흐름부터 업무 단위 도구로 바꾼다.

기존 서비스가 에이전트 호출을 위해 보강할 것:

- **신원 전파**: 사용자와 에이전트를 함께 기록한다(토큰 교환).
- **멱등성**: LLM은 재시도가 잦으므로 쓰기 API에 멱등키를 필수로 한다.
- **에러 메시지**: 다음 행동을 알 수 있게 구체적으로 쓴다.
- **호출량 제한**: 에이전트 트래픽에 별도 쿼터를 둔다.

### eShopOnContainers에서 확인한 것 [코드]

Microsoft 레퍼런스 앱(dev 브랜치, 현재 archived)은 위 구조와 같다. 단, 오류 보강과 fallback은 없다.

```
// 게이트웨이(Envoy): 경로만 보고 넘김
/c/* → catalog   /b/* → basket   /* → aggregator(BFF)

// BFF: 장바구니 갱신 (조회 조합 + 검증)
basket  = basket.get(buyerId)
catalog = catalog.get(productIds)
for item in items:
    if item not in catalog: return 400 "없는 상품"
    basket.add(item, price = catalog.price)
basket.save()

// BFF: 주문 초안 (부작용 없음)
return ordering.draft(basket.get(id))

// 오류 처리: 하위 gRPC 에러를 null로 삼킴
catch grpcError: return null

// 주문 확정: BFF를 거치지 않음 (이벤트 코레오그래피 Saga)
checkout → UserCheckoutAccepted → 주문 생성 → StockConfirmed/Rejected → PaymentSucceeded/Failed
```

| 주제 | eShop |
| --- | --- |
| 게이트웨이는 로직 없는 프록시 | 확인 (Envoy) |
| BFF에는 구현이 필요 | 확인 (aggregator의 조합·검증 코드) |
| 여러 서비스 트랜잭션은 BFF 밖에서 | 확인 (이벤트 Saga) |
| 오류 보강, fallback | 없음 (문자열 400, null로 삼킴) |

## 오류 처리

MCP는 업무 에러를 실패 응답이 아니라 정상 결과 안의 `isError: true`로 돌려준다 [공식]. 모델이 에러를 읽고 스스로 고쳐 다시 시도하게 하려는 것이다. 에러 문장에 무엇을 쓸지는 사양이 아니라 실무 관행이다.

| 상황 | REST BFF | MCP |
| --- | --- | --- |
| 성공 | 200 + 본문 | 결과 `content` |
| 업무 에러 (품절) | 409 + problem+json (RFC 9457) | 결과 `isError: true` |
| 하위 서비스 장애 | 503 | 결과 `isError: true` |
| 없는 도구, 요청 형식 오류 | 404, 400 | JSON-RPC `error` (프로토콜 에러) |
| 주 독자 | 클라이언트 코드 (상태 코드로 분기) | 모델 (문장을 읽고 판단) |

- 입력값 검증 실패는 2025-06-18판에서 어느 쪽인지 모호했다. SEP-1303이 실행 에러 쪽으로 옮기자고 제안했다. 2025-11-25판 반영 여부는 [추정].
- 일부 클라이언트는 `isError` 문장을 버리고 "Function failed"만 모델에 넘기는 버그 보고가 있다(Microsoft agent-framework #10688). 쓰는 클라이언트를 확인해야 한다.
- REST에도 추가 문맥을 담는 표준 자리가 있다. RFC 9457 본문 예제가 `balance`(문맥)와 `accounts`(다음 행동 링크)를 확장 필드로 싣는다 [공식]. Zalando와 adidas 가이드라인은 모든 에러에 이 형식을 의무화한다.

### 오류 보강은 누가 하나

웹은 상품 화면이 사이즈별 재고를 미리 보여주므로 주문 에러에 대안을 실을 필요가 없다. 에이전트는 그 화면 맥락이 없다. 그래서 공통 서비스는 사실만 돌려주고, 채널 어댑터가 필요에 따라 보강한다 [설계].

| 레이어 | 하는 일 |
| --- | --- |
| 재고 서비스 | 사실만 알림: `{code: OUT_OF_STOCK, sku, size}` |
| 주문 유스케이스 서비스 | 같은 사실 에러를 웹과 에이전트에 똑같이 전달 |
| 웹 BFF | 에러 코드를 "품절" 문구로 바꾸고 상품 화면을 다시 그림 |
| MCP 어댑터 | 기존 재고 조회 API를 한 번 더 호출해 가능한 사이즈를 덧붙이고, 다음에 부를 도구를 알려줌 |
| GenUI | 사이즈 선택 카드를 그림 |

- **어댑터에 둬도 되는 것**: 기존 조회 결과 덧붙이기(집계), 다음 도구 힌트.
- **어댑터에 두면 안 되는 것**: 새로운 판단(유사 상품 추천, 쿠폰 적용). 도메인 서비스에 두고 `recommend_alternatives` 같은 별도 도구로 연다.
- **에러를 미리 막기**: `prepare_order` 도구 설명에 "먼저 `get_product_availability`로 확인"이라고 적는다. 보강은 안전망이다.

MSA에서 실패 시 대안을 보여주는 것은 fallback(graceful degradation)이라고 부른다. Saga의 compensation(되돌리기)과는 다른 개념이다.

### 예시 코드 [설계, 레퍼런스 샘플 없음]

```
// REST BFF
try:
    return ordering.draft(basket)
catch OutOfStock(sku, size):
    sizes = inventory.availableSizes(sku)          // 기존 조회 API로 보강
    return 409 problem+json {
        type: "/probs/out-of-stock", detail: "270 사이즈 품절",
        sku, size, alternatives: sizes,
        links: { retry: "/order/draft?size={size}" } }
catch ServiceDown:
    return 503 problem+json { detail: "주문 일시 중단", retryAfter: 30 }

// MCP 어댑터: prepare_order 도구
try:
    return { content: draft }
catch OutOfStock(sku, size):
    sizes = inventory.availableSizes(sku)
    return { isError: true,
             content: "270 품절. 265·275 가능. prepare_order(size=…)로 재시도",
             structuredContent: { sku, size, alternatives: sizes } }
catch ServiceDown:
    return { isError: true, content: "주문 서비스 일시 중단. 30초 후 재시도" }
```

## 등록과 배포

서비스팀은 도구를 만들어 게이트웨이에 등록하고, 플랫폼팀은 누구에게 무엇을 보여줄지 정한다. 사용자는 로그인해서 자기 권한만큼의 도구를 쓴다. 사용자가 MCP를 직접 등록하는 구조가 아니다.

```
[서비스팀]  주문 MCP 서버 개발 → 게이트웨이에 등록 (플랫폼팀 검토)
[플랫폼팀]  팀·역할별 묶음(가상 서버) + 정책 설정
[사용자]   GenUI 로그인
   → GenUI가 사용자 토큰으로 게이트웨이 연결
   → 게이트웨이: 신원 확인 → 정책으로 도구 목록 필터링 → 목록 반환
   → 에이전트: 필요한 도구 선택 (tool search)
   → 게이트웨이: 호출 인가 + 토큰 교환 → 서비스팀 MCP → 유스케이스 서비스
```

| 기능 | 어디서 | 하는 일 | 근거 |
| --- | --- | --- | --- |
| 가상 MCP 서버 | 게이트웨이 | 여러 MCP 서버의 도구를 골라 팀·역할별 엔드포인트 하나로 묶음 | [벤더] TrueFoundry, Zuplo, ToolHive, ContextForge. MCP 표준 개념은 아님 |
| 사용자별 필터링 | 정책 엔진 | 권한 없는 도구는 목록에서 숨김 | [공식] OpenFGA MCP 문서 |
| Tool search | 에이전트·모델 | 도구를 미리 다 불러오지 않고 필요할 때 검색(`defer_loading`) | [공식] Anthropic 문서 |

- **프로필은 권한이 정한다.** 사용자는 허용된 범위 안에서 끄고 켜는 정도만 한다.
- **도구가 많을수록 선택 정확도가 떨어진다.** 업무 단위로 묶어 개수를 줄이고 tool search를 쓴다.
- **자동 인식은 도구 설명만큼만 된다.** 에이전트는 이름, 설명, 입력 스키마만 본다. 등록 시 플랫폼팀이 설명 품질과 쓰기 도구 표시를 검토한다.
- **DB·레이크하우스는 원본 SQL을 열지 않는다.** 읽기 전용 계정, 행·열 접근 통제, 시맨틱 레이어(지표 조회 도구)를 둔다.

## GenUI UX 범위

GenUI는 흩어진 정보를 그때그때 한 화면으로 엮어 판단을 돕는 데 강하다. 매일 반복하는 정형 작업, 대량 편집, 정밀한 조작에는 기존 화면이 낫다 [설계, 속도·정확성 한계는 공식].

| 기능 | GenUI가 잘하는 것 | 기존 화면이 나은 것 |
| --- | --- | --- |
| List | 의도에 맞춘 즉석 목록 ("이번 주 내 모듈의 High 결함 중 리뷰 안 된 것") | 수천 건 넘기기, 정렬, 다중 선택, 그리드 |
| Detail | 여러 시스템을 엮은 상세 (결함 + 관련 CL + 리뷰 상태 + 담당자) | 한 개체의 표준 상세 (큰 차이 없음) |
| Create | 말로 요청 → 채워진 초안 폼 → 사람이 확인 후 제출 | 단계·검증이 많은 마법사형 입력 |
| Update | 단건 변경을 확인 카드로 ("이 결함 오탐으로 표시") | 대량 일괄 수정, 표 안에서 바로 고치기 |
| Delete·고위험 | 정해진 확인 컴포넌트로만. 에이전트 단독 실행 금지 | 감사·규제가 걸린 승인 화면 |

맞는 업무:

- 도구를 오가며 대조해야 하는 일 (리뷰 게이트 트리아지, 빌드 실패 추적)
- 한 번 보고 버리는 분석 ("지난달 리뷰 대기 시간과 결함 유입 추이 비교")
- 처음 해보는 일의 안내 (온보딩, 낯선 시스템)
- 대안 2\~3개를 나란히 놓고 고르기

안 맞는 업무:

- 하루 수십 번 반복하는 일. 사람은 버튼 위치를 손에 익혀 쓴다.
- 응답 속도가 중요한 일. 구글은 생성에 1분 이상 걸릴 수 있다고 밝혔다.
- 정확성이 절대적인 화면(재무 수치, 감사 기록). 구글은 가끔 부정확한 결과가 나온다고 인정했다.
- 대량 데이터 조작.

현실적인 구성은 혼합형이다. GenUI는 입구이자 연결 담당이다. 간단한 처리는 GenUI 안의 승인 카드에서 끝내고, 무거운 작업은 기존 앱 화면으로 딥링크한다. 미리 만든 컴포넌트를 조합하는 A2UI 방식이면 일관성과 정확성 문제가 상당 부분 줄어든다.

## 사내 개발툴 적용 구성안

GHES·Gerrit·Coverity·Perforce 환경에서는 벤더 MCP 서버가 있는 곳은 그것을 쓰고, Gerrit과 Coverity는 사내에서 MCP 서버를 만든다. Submit 차단 같은 규칙은 Gerrit이 최종 강제한다 [설계].

```
GenUI 클라이언트 (A2UI 렌더러 + 사내 컴포넌트 카탈로그)
   │ AG-UI
GenUI 에이전트
   │ MCP (사용자 OAuth 토큰)
agentgateway ── OpenFGA/OPA: 도구 노출·인자 인가, 감사 로그
   │ (도구별 토큰 재발급, passthrough 금지)
   ├ github-mcp-server(로컬) → GHES
   ├ p4mcp-server(--readonly부터) → Perforce
   ├ 사내 Gerrit MCP → Gerrit (Submit Requirements가 최종 강제)
   ├ 사내 Coverity MCP → Coverity
   └ 연결 테이블 MCP → 확정 키 기반 매핑 (수집: 이 repo의 Airbyte Gerrit 커넥터)
```

**엔티티 그래프**는 "이것과 저것은 같은 작업"이라는 ID 연결만 저장하는 중앙 DB다. 공식 표준이나 레퍼런스는 없고 Harness 같은 벤더 제품만 있다. 엔티티 해석은 티어도 에러가 나지 않고 자신 있게 틀린 답을 내기 때문에 가장 위험한 단계다.

- 확정 키만 쓴다: Gerrit `Change-Id`, 커밋 메시지 속 CL 번호, Coverity 스냅샷 리비전.
- 그래프 DB부터 만들지 않고 연결 테이블로 시작한다.
- 강제가 아니라 조회와 화면 구성에만 쓴다.

사내 서비스 도입 순서(출발점 글의 제안): AI Pre-Review → 빌드 실패 원인 추적 → Coverity 자동 트리아지 → Perforce·Git 통합 검색. 결과물은 새 포털이 아니라 기존 리뷰·CI 동선에 넣는다.

| 용도 | 오픈소스 | 비고 |
| --- | --- | --- |
| 선언형 GenUI | google/A2UI | 1.0, 사내 컴포넌트 카탈로그 정의 |
| 도구 내장 UI | modelcontextprotocol/ext-apps | MCP Apps 공식 SDK |
| 에이전트↔프론트 | AG-UI, CopilotKit | A2UI 연동 예제 |
| MCP 게이트웨이 | agentgateway (LF/AAIF) | 도구·인자 인가, OPA·OpenFGA 연동 |
| 정책 엔진 | OPA, Cedar, OpenFGA | 복잡한 로직 OPA, 정적 분석 Cedar, 관계 기반 도구 노출 OpenFGA |
| 워크플로우 | Temporal | MCP 도구를 내구성 워크플로우로 |
| GHES 연결 | github/github-mcp-server | GHES는 로컬 서버만 지원 (`GITHUB_HOST`) |
| Perforce 연결 | perforce/p4mcp-server | `--readonly` 플래그. 공식/커뮤니티 지원 여부는 출처마다 다름 |
| Gerrit·Coverity | 확인된 공식 MCP 서버 없음 | 사내 개발 |
| BFF 레퍼런스 | eShopOnContainers | Envoy + aggregator, archived |

## 정정 이력

검토 중 처음 답이 틀려 바로잡은 항목이다. 같은 오류를 반복하지 않기 위해 남긴다.

| # | 처음 답 | 바로잡은 내용 | 계기 |
| --- | --- | --- | --- |
| 1 | 정책 엔진이 엔티티 그래프를 보고 "치명 결함이면 Submit 금지"를 판정 | 그것은 비즈니스 규칙이다. Gerrit Submit Requirements에 둔다. 정책 엔진은 인가만 | 사용자 지적 |
| 2 | 게이트웨이가 사용자 토큰을 그대로 전달 | token passthrough는 MCP 보안 규칙 위반. 토큰 교환 사용 | 공식 문서 조사 |
| 3 | "백엔드 근간을 뒤집는 변화" (출발점 글) | 새 채널 추가 + 보강 수준 | BFF 논의 |
| 4 | "0.5초 내 렌더링" (출발점 글) | 근거 없음. 구글은 1분 이상 걸릴 수 있다고 밝힘 | 공식 문서 조사 |
| 5 | 대체 사이즈를 유스케이스 서비스의 공통 에러에 포함 | 웹 화면이 재고를 미리 보여주므로 불필요. 공통은 사실만, 보강은 채널 어댑터 | 사용자 반론 |
| 6 | MCP 게이트웨이로 단순 프록시하면 된다는 인상 | 게이트웨이(프록시)와 MCP 서버(구현 필요한 BFF)는 별개 컴포넌트 | 사용자 지적 |
| 7 | 오류 보강 샘플로 eShopOnContainers 추천 | 코드 확인 결과 보강·fallback 없음 | 코드 확인 |
| 8 | 엔티티 그래프를 표준 구성요소처럼 제시 | 표준 없음, 벤더 제품만. 조회 전용 연결 테이블로 축소 | 공식 문서 조사 |

공통 원인은 세 가지다.

1. 패턴 이름을 먼저 내놓고, 컴포넌트별 입력·출력·로직 유무를 검증하지 않았다.
2. 지적받은 부분만 고쳐 전체 그림이 어긋났다.
3. 웹 채널과 비교하는 반론 점검을 처음부터 하지 않았다.

## 미검증 항목과 열린 질문

아래 항목은 출처를 확인하지 못했거나 설계 결정이 남아 있다.

미검증:

- 구글 논문의 82.8%/92.6% 수치. 원문 PDF 표에는 마크다운 대비 90.5% 승률로 보이나 추출이 깨져 있어 재확인 필요
- 2026년 하반기 투자 소식(Serval 1.5억 달러, Runlayer 시리즈 B, Dust 시리즈 B 등)
- SEP-1303(입력 검증 에러를 실행 에러로)의 2025-11-25판 반영 여부
- Databricks·Snowflake의 공식 MCP 서버
- Netflix fallback 원문 사례(개인화 추천 실패 시 인기 목록)
- perforce/p4mcp-server의 공식 지원 여부
- Docker MCP Gateway의 profile 기능

열린 질문:

- [ ] BFF에서 오류를 보강한 실제 기업 사례나 레퍼런스 샘플이 있는가
- [ ] 에이전트용 BFF를 서비스팀마다 둘지, 플랫폼팀이 공통으로 둘지
- [ ] 엔티티 연결 테이블의 스키마와 수집 주기 (이 repo의 Airbyte Gerrit 커넥터 기준)
- [ ] 첫 파일럿으로 어떤 워크플로를 고를지 (Coverity 결함 + Gerrit 리뷰 통합 화면 등)
- [ ] 사내 A2UI 컴포넌트 카탈로그 10\~15종의 목록

## 출처

공식·표준:

- [Generative UI 논문 (arXiv 2604.09577)](https://arxiv.org/abs/2604.09577) · [Google Research 블로그](https://research.google/blog/generative-ui-a-rich-custom-visual-interactive-user-experience-for-any-prompt/)
- [Introducing A2UI](https://developers.googleblog.com/en/introducing-a2ui-an-open-project-for-agent-driven-interfaces/) · [A2UI 1.0](https://developers.googleblog.com/en/a2ui-1-0-generative-ui) · [google/A2UI](https://github.com/google/A2UI)
- [MCP Apps 발표](https://blog.modelcontextprotocol.io/posts/2025-11-21-mcp-apps/) · [SEP-1865](https://modelcontextprotocol.io/seps/1865-mcp-apps-interactive-user-interfaces-for-mcp) · [ext-apps](https://github.com/modelcontextprotocol/ext-apps)
- [MCP Spec: Tools (Error Handling)](https://modelcontextprotocol.io/specification/2025-06-18/server/tools) · [SEP-1303](https://github.com/modelcontextprotocol/modelcontextprotocol/issues/1303)
- [MCP Security Best Practices](https://modelcontextprotocol.io/specification/latest/basic/security_best_practices) · [MCP Tool Annotations](https://blog.modelcontextprotocol.io/posts/2026-03-16-tool-annotations/)
- [Anthropic: Writing effective tools for agents](https://www.anthropic.com/engineering/writing-tools-for-agents) · [Tool search tool](https://platform.claude.com/docs/en/agents-and-tools/tool-use/tool-search-tool) · [Advanced tool use](https://www.anthropic.com/engineering/advanced-tool-use)
- [OWASP Top 10 for Agentic Applications](https://genai.owasp.org/2025/12/09/owasp-top-10-for-agentic-applications-the-benchmark-for-agentic-security-in-the-age-of-autonomous-ai/)
- [Gerrit Submit Requirements](https://gerrit-review.googlesource.com/Documentation/config-submit-requirements.html) · [Gerrit Labels](https://gerrit-review.googlesource.com/Documentation/config-labels.html)
- [agentgateway 소개](https://agentgateway.dev/docs/about/introduction) · [agentgateway MCP authz](https://agentgateway.dev/docs/mcp/mcp-authz/) · [AAIF agentgateway](https://aaif.io/blog/agentgateway-joins-aaif-as-an-open-gateway-for-agentic-ai-infrastructure)
- [OpenFGA: MCP authorization](https://openfga.dev/docs/modeling/agents/mcp-authorization) · [AWS: AgentCore와 Cedar](https://aws.amazon.com/blogs/security/why-policy-in-amazon-bedrock-agentcore-chose-cedar-for-securing-agentic-workflows/)
- [Azure: Backends for Frontends](https://learn.microsoft.com/en-us/azure/architecture/patterns/backends-for-frontends) · [Azure: Cloud Design Patterns](https://learn.microsoft.com/en-us/azure/architecture/patterns/)
- RFC 9457 Problem Details for HTTP APIs (IETF) · [Zalando RESTful API Guidelines](https://opensource.zalando.com/restful-api-guidelines/)
- [GitHub MCP 엔터프라이즈 설정](https://docs.github.com/en/copilot/how-tos/copilot-in-your-ide/customize-copilot/extend-copilot-with-tools-and-context/enterprise-configuration) · [perforce/p4mcp-server](https://github.com/perforce/p4mcp-server)

코드:

- [eShopOnContainers Web.Bff.Shopping aggregator](https://github.com/dotnet-architecture/eShopOnContainers/tree/dev/src/ApiGateways/Web.Bff.Shopping/aggregator) · [Envoy webshopping 설정](https://github.com/dotnet-architecture/eShopOnContainers/blob/dev/src/ApiGateways/Envoy/config/webshopping/envoy.yaml) · [BFF implementation 위키](https://www.github.com/dotnet-architecture/eShopOnContainers/wiki/BFF-implementation)

벤더·커뮤니티:

- [CopilotKit Generative UI](https://github.com/CopilotKit/generative-ui) · [AWS: AG-UI on AgentCore](https://aws.amazon.com/blogs/machine-learning/build-generative-ui-for-ai-agents-on-amazon-bedrock-agentcore-with-the-ag-ui-protocol/)
- [Temporal: Durable MCP](https://temporal.io/blog/durable-mcp-how-to-give-agentic-systems-superpowers) · [Arcade: MCP + Temporal](https://arcade.dev/blog/making-mcp-durable-with-temporal)
- [TrueFoundry: Virtual MCP Server](https://truefoundry.com/docs/ai-gateway/mcp/virtual-mcp-server) · [Zuplo MCP Gateway](https://zuplo.com/mcp-gateway) · [IBM ContextForge](https://github.com/ibm/mcp-context-forge)
- [Harness: Software Delivery Knowledge Graph](https://www.harness.io/blog/knowledge-graphs-for-software-delivery-architectural-approach) · [Atlan: 지식 그래프 함정](https://atlan.com/know/ai-agent/knowledge-graph/enterprise-knowledge-graph-pitfalls.md)
- [microsoft/agent-framework #10688](https://github.com/microsoft/agent-framework/issues/10688)
