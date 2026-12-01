-- 카탈로그: silver.jaffle_shop. 이름·읽기 규칙은 _catalog/jaffle_shop/bronze.sql 머리말과 같다.
-- order_lines: 한 행 = 주문 품목 하나. 스냅샷(dt/hr 폴더)마다 전체가 들어 있다. dt, hr 는 폴더 이름이라 열이 아니다.
CREATE SCHEMA IF NOT EXISTS silver.jaffle_shop;

CREATE VIEW IF NOT EXISTS silver.jaffle_shop.order_lines AS
  FROM read_csv(lake_csv_pattern('silver.jaffle_shop.order_lines'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, allow_empty = getvariable('csv_allow_empty'),
                types = {
                  'snapshot_at': 'TIMESTAMP', 'bronze_run': 'VARCHAR',
                  'store_id': 'VARCHAR', 'store_name': 'VARCHAR', 'store_opened_at': 'TIMESTAMP', 'store_tax_rate': 'DOUBLE',
                  'order_id': 'VARCHAR', 'ordered_at': 'TIMESTAMP', 'customer_id': 'VARCHAR', 'customer_name': 'VARCHAR',
                  'order_subtotal': 'INTEGER', 'order_tax_paid': 'INTEGER', 'order_total': 'INTEGER',
                  'order_item_id': 'VARCHAR', 'sku': 'VARCHAR', 'product_name': 'VARCHAR', 'product_type': 'VARCHAR',
                  'product_price': 'INTEGER'});
