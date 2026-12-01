---
status: accepted
date: 2026-12-01
---

# 카탈로그는 table마다 view 하나로 두고, 경로는 root · table 이름 · 파일 패턴 세 부분으로 만든다

ADR 0002는 table마다 `_types()`, `_path()`, 읽기 macro를 두었다. table이 늘 때마다 macro가 세 개씩 늘어 카탈로그를 읽기 어려웠다(ADR 0003 Consequences).
그래서 table마다 view 하나만 두고, 타입과 `read_csv` 옵션을 view DDL에 직접 쓴다. 이 ADR은 ADR 0002를 대체한다. ADR 0003(CSV를 쓰는 동안 DuckLake를 쓰지 않음)은 그대로 둔다.

## 결정

1. **경로 세 부분**: `root`(`DATA_ROOT`), table 이름 `<tier>.<system_type>.<table>`, 파일 패턴 `/**/*.csv*`.
   - `lake_path(name)` = `<root>/<tier>/<system_type>/<table>`. `COPY ... TO`에 쓴다.
   - `lake_csv_pattern(name)` = `lake_path(name) || '/**/*.csv*'`. view가 읽을 때 쓴다.
   - `base.sql`의 macro는 이 두 개뿐이다.
2. **view**: `_catalog/<system_type>/<tier>.sql`에 table마다 `CREATE VIEW IF NOT EXISTS <tier>.<system_type>.<table> AS FROM read_csv(lake_csv_pattern('…'), types = {…}, …)`를 둔다. bronze view는 `filename` 열을 더한다(실행 고르기).
3. **읽는 tier의 카탈로그만 `.read`한다**: 아직 쓰지 않은 table의 view는 열이 `empty BOOLEAN` 하나다(결정 8). 변환 SQL은 앞 단계가 이미 쓴 tier만 읽으므로 열이 맞다. 쓰는 tier는 `lake_path`로만 쓴다.
4. **본문에 직접 쓰는 것**: 파일 목록(`glob(...)`. 행이 없는 파일도 세야 한다)과 가장 늦은 스냅샷 거르기(`QUALIFY snapshot_at = max(snapshot_at) OVER ()`).
5. **`_sample/`**: origin은 00번 본문이 직접 읽는다. source는 `_sample.sql`의 view로 읽는다. 00번은 source를 쓰므로 `_sample.sql`을 읽지 않는다.
6. **작업 폴더**: `run.sh`와 `ui.sh`는 자기 폴더(`WORKSPACE` = `pipeline/`)로 `cd`한다. SQL의 `.read` 경로, `INIT_FILES`, 데이터 기본값(`../s3-local`, `../source`, `../build`)은 `pipeline/` 기준이다. 스크립트 기본값과 `.env` 읽기는 `pipeline/_base.sh`에 둔다.
7. **두 번 읽어도 된다**: `_init`과 `_catalog`의 DDL은 `IF NOT EXISTS`로 쓴다. 먼저 만든 정의가 남는다.
8. **view는 파일이 없어도 만든다**: 모든 view의 `read_csv`에 `allow_empty = getvariable('csv_allow_empty')`를 준다(DuckDB 2.0 옵션). 기본값 `true`는 `base.sql`에 있고, 아직 환경 변수로 받지 않는다. 이 옵션이 없으면 view를 만들 때 `No files found`로 실패하고, DuckDB CLI는 그 `-cmd`에서 멈춰 `ui.sh`가 뜨지 않는다.

## Considered Options

- **ADR 0002의 table macro 유지**: 쓰지 않은 table도 선언할 수 있다. 하지만 table마다 macro가 세 개다.
- **view(선택)**: table마다 선언이 하나다. 대신 쓰지 않은 table의 view는 실패한다. 결정 3의 규칙으로 피한다.

## Consequences

- `read_csv` 옵션(`header`, `all_varchar`, `allow_quoted_nulls`, `hive_partitioning`)이 view마다 반복된다.
- `ui.sh`는 모든 카탈로그를 읽는다. 아직 쓰지 않은 tier도 view가 만들어진다.
- 파일이 없는 동안 view의 열은 `empty BOOLEAN` 하나다. 열 이름을 쓰는 질의는 `Binder Error`로 실패한다. 같은 세션에서 파일이 생기면 바로 원래 열로 조회된다(2026-12-01 DuckDB 2.0.0에서 확인).
- 경로를 잘못 써도 view는 오류 없이 0행을 돌려준다. 단계 순서가 틀려도 실행은 이어지고, `90` 검사가 `false`로 드러낸다.
- 실행 순서는 파일을 쓰는 순서(`01` → `20` → `30`/`31` → `90`)를 따른다. view는 파일만 읽고 다른 view를 읽지 않으므로 카탈로그 `.read` 순서는 결과를 바꾸지 않는다.
- view 안의 `getvariable('root')`는 조회할 때 읽는다(2026-12-01 DuckDB 2.0.0에서 확인).
- `INIT_FILES` 값이 `pipeline/_init/...`에서 `_init/...`로 바뀐다. gh `env` 입력과 Kestra `inputs.env`의 값도 함께 바꾼다.
