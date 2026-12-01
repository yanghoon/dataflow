-- origin.raw_*(전체 6년치) → source.raw_*(START_DAY부터 DAYS일)
-- DuckDB가 원본 주소에서 흘려 읽으며 자른다. 원본 전체(약 550MB)를 받지만 디스크에는 잘린 결과만 남는다.
-- 원본 형식(열 이름, 값 표기)을 바꾸지 않는다. 모든 열을 문자열로 읽고 그대로 쓴다.
-- source 를 쓰는 단계라 _sample.sql(source view)은 읽지 않는다. origin 은 이 파일만 읽으므로 여기서 직접 읽는다.
.read _init/base.sql
-- 참조 테이블(층 · 읽기/쓰기 · 이름 · 쓰임)
--   origin  읽기  <origin_root>/raw_<table>.csv               자르기 전 원본 5개 표(stores, orders, order_items, customers, products)
--   source  쓰기  <source_root>/jaffle_shop/raw_<table>.csv   기간만큼 자른 시험용 원본 5개 표
INSTALL httpfs;
LOAD httpfs;

-- 주문: 기간 안의 것만
CREATE TEMP TABLE raw_orders AS
FROM read_csv(getvariable('origin_root') || '/raw_orders.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
              types = {'id': 'VARCHAR', 'customer': 'VARCHAR', 'ordered_at': 'VARCHAR', 'store_id': 'VARCHAR',
                       'subtotal': 'VARCHAR', 'tax_paid': 'VARCHAR', 'order_total': 'VARCHAR'})
WHERE ordered_at::TIMESTAMP >= getvariable('start_day')::TIMESTAMP
  AND ordered_at::TIMESTAMP <  getvariable('start_day')::TIMESTAMP + to_days(getvariable('days'));

-- 품목: 잘라낸 주문에 딸린 것만
CREATE TEMP TABLE raw_order_items AS
FROM read_csv(getvariable('origin_root') || '/raw_order_items.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
              types = {'id': 'VARCHAR', 'order_id': 'VARCHAR', 'sku': 'VARCHAR'})
WHERE order_id IN (SELECT id FROM raw_orders);

-- 매장: 기간이 끝나기 전에 연 매장(기간 중에 여는 매장도 포함)
CREATE TEMP TABLE raw_stores AS
FROM read_csv(getvariable('origin_root') || '/raw_stores.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
              types = {'id': 'VARCHAR', 'name': 'VARCHAR', 'opened_at': 'VARCHAR', 'tax_rate': 'VARCHAR'})
WHERE opened_at::TIMESTAMP < getvariable('start_day')::TIMESTAMP + to_days(getvariable('days'));

-- 고객, 상품: 시각 열이 없어 전체
CREATE TEMP TABLE raw_customers AS  -- 고객 전체
FROM read_csv(getvariable('origin_root') || '/raw_customers.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
              types = {'id': 'VARCHAR', 'name': 'VARCHAR'});
CREATE TEMP TABLE raw_products AS  -- 상품 전체
FROM read_csv(getvariable('origin_root') || '/raw_products.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
              types = {'sku': 'VARCHAR', 'name': 'VARCHAR', 'type': 'VARCHAR', 'price': 'VARCHAR', 'description': 'VARCHAR'});

COPY raw_orders      TO (getvariable('source_root') || '/jaffle_shop/raw_orders.csv')      (FORMAT csv, HEADER true);
COPY raw_order_items TO (getvariable('source_root') || '/jaffle_shop/raw_order_items.csv') (FORMAT csv, HEADER true);
COPY raw_stores      TO (getvariable('source_root') || '/jaffle_shop/raw_stores.csv')      (FORMAT csv, HEADER true);
COPY raw_customers   TO (getvariable('source_root') || '/jaffle_shop/raw_customers.csv')   (FORMAT csv, HEADER true);
COPY raw_products    TO (getvariable('source_root') || '/jaffle_shop/raw_products.csv')    (FORMAT csv, HEADER true);

SELECT * FROM (VALUES
  ('source.raw_orders',      (SELECT count(*) FROM raw_orders)),
  ('source.raw_order_items', (SELECT count(*) FROM raw_order_items)),
  ('source.raw_stores',      (SELECT count(*) FROM raw_stores)),
  ('source.raw_customers',   (SELECT count(*) FROM raw_customers)),
  ('source.raw_products',    (SELECT count(*) FROM raw_products))
) v(written, rows);
