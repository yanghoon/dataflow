---
status: accepted
date: 2026-11-17
---

# 모든 층을 CSV로 두는 동안 테이블 카탈로그(DuckLake, Unity Catalog)는 쓰지 않고, 카탈로그 macro(ADR 0002)로 버틴다

카탈로그 macro(`_types()`, `_path()`, 읽기 macro)가 표와 층마다 늘어 SQL이 복잡해졌다. DuckLake나 Unity Catalog를 쓰면 위치와 타입을 카탈로그가 보관해 SQL에서 지울 수 있다. 하지만 둘 다 데이터 파일을 Parquet(Delta)으로만 쓰므로 "모든 층 CSV"와 함께 할 수 없다. 그래서 CSV를 유지하는 동안은 추가 컴포넌트 없이 ADR 0002의 macro를 쓰고, 실버와 골드를 Parquet으로 바꾸기로 하면 그때 DuckLake로 옮긴다.

## Considered Options

| | 추가 컴포넌트 | 데이터 형식 | 위치·타입 선언 | SQL |
|---|---|---|---|---|
| **카탈로그 macro(선택)** | 없음 | CSV 유지, `dt=/hr=` 폴더와 파일 이름 그대로 | 층별 `_catalog/*.sql` | `FROM silver_order_lines()`, `COPY … TO (…_path())` |
| DuckLake | DuckDB 확장 + 카탈로그 DB(로컬 DuckDB 파일, 여럿이 쓰면 Postgres) | Parquet. 기존 파일 등록(`ducklake_add_data_files`)도 Parquet만 문서에 있다. 폴더는 Hive 방식이지만 파일 이름은 DuckLake가 정한다 | 카탈로그 DB | `FROM lake.silver.order_lines`, `INSERT INTO …` |
| Unity Catalog OSS | UC 서버(Java) + DuckDB `unity_catalog`·`delta` 확장 | Delta(Parquet 기반) | UC 서버 | DuckLake와 비슷. 문서상 DuckDB 쪽 `CREATE TABLE`에 제약이 있어 Spark나 UC CLI가 필요할 수 있다 |
| dbt-duckdb | Python, dbt | CSV 가능(`materialized='external'`) | `sources.yml`, 모델 yml | `{{ ref() }}`, `{{ source() }}` |

- DuckLake는 Parquet을 받아들이면 가장 깔끔하다. 타입이 카탈로그에 남고, 스냅샷·시간 여행도 따라온다. DuckLake 1.1은 DuckDB 2.0 이상이 필요하며 지금 쓰는 버전과 맞는다.
- Unity Catalog는 서버와 Delta가 함께 들어와 이 문제에는 과하다.
- dbt는 경로와 의존 순서를 `source()`, `ref()`로 대신하지만 타입 변환은 SQL에 남는다. 카탈로그가 복잡하다는 문제만 보면 도구를 하나 더 들일 이유가 약하다. `external`과 `partition_by`를 함께 쓸 때 실패한다는 보고(dbt-duckdb issue #232)도 있다. dbt로 옮길 때의 대응은 ADR 0002의 표를 따른다.
- 뷰나 인자 없는 macro, 표를 인자로 고르는 macro 하나로 줄이는 방법은 ADR 0002에서 이미 버렸다(만들 때 파일을 읽음, dbt source 단위와 맞지 않음).

## Consequences

- 표가 늘 때마다 `_types()`, `_path()`, 읽기 macro를 더해야 한다. 복잡함은 줄지 않고 한 곳에 모일 뿐이다.
- 브론즈는 수집기(Airbyte 등)가 쓰는 CSV라 DuckLake로 옮겨도 파일 읽기 macro로 남는다. 옮기는 범위는 실버와 골드다.
- DuckLake로 옮기면 ADR 0001의 "폴더에 파일이 그대로 보임"은 유지되지만, 파일 이름 규칙(B1~B7, `data_0.csv`)은 실버와 골드에서 DuckLake 규칙으로 바뀐다.
- 위 비교는 2026-11-17 공식 문서 기준이고 직접 실행하지 않았다.
  - DuckLake: <https://ducklake.select/docs/stable/duckdb/introduction>, <https://ducklake.select/docs/stable/duckdb/metadata/adding_files>, <https://ducklake.select/docs/stable/duckdb/usage/choosing_a_catalog_database>
  - Unity Catalog: <https://duckdb.org/docs/2.0/core_extensions/unity_catalog>, <https://duckdb.org/2026/05/07/delta-uc-updates>
  - dbt-duckdb: <https://docs.getdbt.com/reference/resource-configs/duckdb-configs>
