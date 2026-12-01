-- 카탈로그: bronze.jaffle_shop(수집 결과, 원본 형식 그대로). ADR lakehouse/0005, 0008.
--   이름: <tier>.<system_type>.<table>   tier = catalog(_init/base.sql 의 ATTACH), system_type = schema, table = view
--   읽기: FROM <tier>.<system_type>.<table>. view 가 read_csv(lake_csv_pattern('…'), types = {…}) 로 읽는다.
--         types 는 열 이름 → 타입. 이름으로 맞추므로 열 이름이 바뀌거나 빠지면 읽기가 실패한다.
--   쓰기: COPY … TO (lake_path('<tier>.<system_type>.<table>')). 본문은 쓰는 tier의 카탈로그를 읽지 않는다.
-- view 는 allow_empty 라 파일이 없어도 만들어진다. 그동안 열은 empty BOOLEAN 하나라 열 이름을 쓰는 질의가 실패하므로, 읽는 tier의 카탈로그만 .read 한다.
-- 읽기 옵션: 모든 열을 문자열로 읽고 types 로 바꾼다. 따옴표 없는 빈 값만 NULL. dt/hr 폴더는 열로 만들지 않는다.
-- 브론즈는 수집기가 쓴 실행 파일(<table>/dt=/hr=/<실행 시각>_<실행 ID>.csv)을 고르려고 filename 열을 더한다.
CREATE SCHEMA IF NOT EXISTS bronze.jaffle_shop;

CREATE VIEW IF NOT EXISTS bronze.jaffle_shop.stores AS
  FROM read_csv(lake_csv_pattern('bronze.jaffle_shop.stores'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'id': 'VARCHAR', 'name': 'VARCHAR', 'opened_at': 'VARCHAR', 'tax_rate': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.jaffle_shop.customers AS
  FROM read_csv(lake_csv_pattern('bronze.jaffle_shop.customers'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'id': 'VARCHAR', 'name': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.jaffle_shop.products AS
  FROM read_csv(lake_csv_pattern('bronze.jaffle_shop.products'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'sku': 'VARCHAR', 'name': 'VARCHAR', 'type': 'VARCHAR', 'price': 'VARCHAR', 'description': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.jaffle_shop.orders AS
  FROM read_csv(lake_csv_pattern('bronze.jaffle_shop.orders'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'id': 'VARCHAR', 'customer': 'VARCHAR', 'ordered_at': 'VARCHAR', 'store_id': 'VARCHAR',
                         'subtotal': 'VARCHAR', 'tax_paid': 'VARCHAR', 'order_total': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS bronze.jaffle_shop.order_items AS
  FROM read_csv(lake_csv_pattern('bronze.jaffle_shop.order_items'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, filename = true, allow_empty = getvariable('csv_allow_empty'),
                types = {'id': 'VARCHAR', 'order_id': 'VARCHAR', 'sku': 'VARCHAR'});
