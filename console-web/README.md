# console-web

VOC 셀프서비스 화면(백로그 B2 1단계)의 프론트엔드 프로토타입이다. 방향은 [사내 플랫폼 프론트엔드](../docs/intent/platform-frontend.md)를 따른다.

- 스택: React 19.3 + Refine core 5 + Mantine 9. `@refinedev/mantine`은 쓰지 않는다.
- 백엔드: 아직 없다. `src/api/dummySelfService.ts`가 0003의 작업 실행 규칙(본인만, 1분 반복 제한, 사람이 이해할 오류)을 흉내 낸다. 감사 로그는 브라우저 콘솔에 `[dummy audit]`로 남는다.

## 시작하기

백엔드가 필요 없다. 더미 API로 브라우저에서 바로 돈다.

### Node.js가 있을 때

Node.js 22.12 이상(권장 24)이 필요하다. 버전은 `package-lock.json`에 고정되어 있으므로 `npm ci`를 쓴다.

```bash
cd console-web
npm ci
npm run dev
```

http://localhost:5173 을 연다. 같은 네트워크의 다른 장비에서는 `http://<이 장비 IP>:5173`으로 열 수 있다(`--host 0.0.0.0`으로 띄운다).

### Docker만 있을 때

Node.js를 설치하지 않고 실행한다. `node_modules`는 Docker 볼륨(`console-web-node-modules`)에 두어서 호스트 폴더를 더럽히지 않는다.

```bash
cd console-web
docker run --rm -v "$PWD":/app -v console-web-node-modules:/app/node_modules -w /app node:24-alpine npm ci
docker run --rm -it -p 5173:5173 -v "$PWD":/app -v console-web-node-modules:/app/node_modules -w /app node:24-alpine npm run dev
```

> **NOTE:** 같은 폴더에서 두 방식을 섞지 않는다. Docker 볼륨의 `node_modules`는 Linux용 바이너리라 macOS·Windows의 Node.js에서 돌지 않는다.

### 점검

```bash
npm run typecheck
npm run lint
npm run build
```

### 열어 볼 주소

| 주소 | 화면 |
| --- | --- |
| `/self-service` | 셀프서비스 작업 목록 |
| `/self-service/unlock-account?src=admin` | 작업 화면 (관리자가 보내는 링크 모양) |
| `/_lab/chat` | 시험: assistant-ui primitives + Mantine, 가짜 런타임 (개발 빌드 전용) |
| `/_lab/compat` | 시험: `@rjsf/mantine` + `@mantine/dates` (개발 빌드 전용) |

## 구조

| 경로 | 내용 |
| --- | --- |
| `src/platform/plugin.ts` | 플러그인 규약 `{ id, 리소스, 라우트, 필요한 권한 }` |
| `src/plugins/self-service/` | 첫 플러그인. 화면은 Refine 훅만 쓴다 |
| `src/app/providers/` | Refine auth·accessControl·data provider. 권한 검사는 화면 표시용이다 |
| `src/app/theme.ts` | 브랜드 토큰. 색 값을 쓸 수 있는 유일한 파일이다 |
| `src/api/` | 백엔드 포트(`SelfServiceApi`)와 더미 구현 |
| `src/lab/` | 시험 페이지. `import.meta.env.DEV`일 때만 번들에 들어간다 |

## 고정한 버전과 이유

| 패키지 | 버전 | 이유 |
| --- | --- | --- |
| `react-router` | 7.18.7 | `@refinedev/react-router` 2.0.4가 `^7`만 받는다(최신은 8.5.3) |
| `typescript` | 6.0.3 | `typescript-eslint` 8.75가 `<6.1`만 받는다(최신은 7.0.2) |
| `@mantine/*` | 9.9.0 | core, hooks, dates는 같은 버전이어야 한다. React `^19.2` 필요 |
