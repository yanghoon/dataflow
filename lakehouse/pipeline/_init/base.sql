-- 공통 초기화. 모든 변환 SQL이 맨 앞에서 읽고, run.sh·ui.sh 도 INIT_FILES 로 먼저 읽는다(작업 폴더 = pipeline/).
-- 환경 변수를 변수로 바꾸는 곳은 이 파일 하나다. 값은 환경 변수(pipeline/.env)로만 바꾼다.
-- 두 번 읽어도 되게 쓴다: 변수는 비어 있을 때만 채우고(먼저 정한 값이 남는다), DDL 은 IF NOT EXISTS 다.
SET VARIABLE origin_root   = coalesce(getvariable('origin_root'), nullif(getenv('SOURCE_URL'), ''),
                                      'https://dbt-tutorial-public.s3.us-west-2.amazonaws.com/long_term_dataset');  -- 자르기 전 원본
SET VARIABLE source_root   = coalesce(getvariable('source_root'), nullif(getenv('SOURCE_ROOT'), ''), '../source');    -- 시험용 원본
SET VARIABLE root          = coalesce(getvariable('root'), nullif(getenv('DATA_ROOT'), ''), '../s3-local');           -- 로컬: ../s3-local, 서버: s3://local
SET VARIABLE start_day     = coalesce(getvariable('start_day'), CAST(coalesce(nullif(getenv('START_DAY'), ''), '2019-09-12') AS DATE));
SET VARIABLE days          = coalesce(getvariable('days'), CAST(coalesce(nullif(getenv('DAYS'), ''), '3') AS INTEGER));
SET VARIABLE every_hours   = coalesce(getvariable('every_hours'), CAST(coalesce(nullif(getenv('BRONZE_EVERY_HOURS'), ''), '3') AS INTEGER));  -- 브론즈 수집 간격
SET VARIABLE emp_as_of_day = coalesce(getvariable('emp_as_of_day'), CAST(coalesce(nullif(getenv('EMP_AS_OF_DAY'), ''), '2000-01-01') AS DATE));  -- employees 스냅샷 날짜
-- _catalog 의 모든 view 에 주는 read_csv allow_empty 값. true 면 파일이 없어도 view 가 만들어진다(열은 empty BOOLEAN 하나, ADR lakehouse/0008).
-- 아직 환경 변수로 받지 않는다. 바꿀 때는 이 줄에 getenv 를 더한다.
SET VARIABLE csv_allow_empty = coalesce(getvariable('csv_allow_empty'), true);

-- table 이름 = <tier>.<system_type>.<table>(ADR lakehouse/0005). tier = catalog, system_type = schema,
-- table = pipeline/_catalog/<system_type>/<tier>.sql 의 view(ADR lakehouse/0008). DuckLake로 옮기면 이 ATTACH 줄만 바꾼다.
-- 수집 흉내용 origin, source 는 tier가 아니라 pipeline/<system_type>/_sample/ 에 둔다.
ATTACH IF NOT EXISTS ':memory:' AS bronze;
ATTACH IF NOT EXISTS ':memory:' AS silver;
ATTACH IF NOT EXISTS ':memory:' AS gold;

-- 경로 = root + table 폴더 + 파일 패턴(ADR lakehouse/0008)
-- table 폴더(COPY TO 용): lake_path('silver.jaffle_shop.order_lines') = <root>/silver/jaffle_shop/order_lines
CREATE MACRO IF NOT EXISTS lake_path(name, root := getvariable('root')) AS root || '/' || replace(name, '.', '/');
-- 읽기 패턴(view 용): table 폴더 아래 모든 파티션 폴더의 CSV(.csv, .csv.gz)
CREATE MACRO IF NOT EXISTS lake_csv_pattern(name, root := getvariable('root')) AS lake_path(name, root := root) || '/**/*.csv*';
