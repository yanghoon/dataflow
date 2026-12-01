-- 로컬 시험용 원본 source(기간만큼 자른 원본). 운영에는 없다(브론즈는 수집기가 쓴다).
-- 데이터 층이 아니라 catalog(ADR lakehouse/0005)로 두지 않는다. table 마다 view 하나(ADR lakehouse/0008).
-- source 를 읽는 01, 90 만 읽는다. source 를 쓰는 00 은 읽지 않는다(view 는 만들 때 파일을 읽는다).
-- 경로: <source_root>/jaffle_shop/<table>.csv. 00 이 같은 경로로 쓴다.
-- 원본 형식을 바꾸지 않으므로 모든 열은 문자열이다.
CREATE VIEW IF NOT EXISTS source_raw_stores AS
  FROM read_csv(getvariable('source_root') || '/jaffle_shop/raw_stores.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'id': 'VARCHAR', 'name': 'VARCHAR', 'opened_at': 'VARCHAR', 'tax_rate': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_raw_orders AS
  FROM read_csv(getvariable('source_root') || '/jaffle_shop/raw_orders.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'id': 'VARCHAR', 'customer': 'VARCHAR', 'ordered_at': 'VARCHAR', 'store_id': 'VARCHAR',
                         'subtotal': 'VARCHAR', 'tax_paid': 'VARCHAR', 'order_total': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_raw_order_items AS
  FROM read_csv(getvariable('source_root') || '/jaffle_shop/raw_order_items.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'id': 'VARCHAR', 'order_id': 'VARCHAR', 'sku': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_raw_customers AS
  FROM read_csv(getvariable('source_root') || '/jaffle_shop/raw_customers.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'id': 'VARCHAR', 'name': 'VARCHAR'});

CREATE VIEW IF NOT EXISTS source_raw_products AS
  FROM read_csv(getvariable('source_root') || '/jaffle_shop/raw_products.csv', header = true, all_varchar = true, allow_quoted_nulls = false,
                types = {'sku': 'VARCHAR', 'name': 'VARCHAR', 'type': 'VARCHAR', 'price': 'VARCHAR', 'description': 'VARCHAR'});
