-- 카탈로그: gold.jaffle_shop. 이름·읽기 규칙은 _catalog/jaffle_shop/bronze.sql 머리말과 같다. 주문 날짜(dt 폴더)별 파티션이고, dt 는 열이 아니다.
CREATE SCHEMA IF NOT EXISTS gold.jaffle_shop;

CREATE VIEW IF NOT EXISTS gold.jaffle_shop.store_daily_sales AS
  FROM read_csv(lake_csv_pattern('gold.jaffle_shop.store_daily_sales'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, allow_empty = getvariable('csv_allow_empty'),
                types = {
                  'snapshot_at': 'TIMESTAMP', 'store_id': 'VARCHAR', 'store_name': 'VARCHAR', 'order_date': 'DATE',
                  'orders': 'BIGINT', 'revenue_cents': 'BIGINT', 'tax_cents': 'BIGINT', 'avg_order_cents': 'BIGINT'});

CREATE VIEW IF NOT EXISTS gold.jaffle_shop.product_daily_sales AS
  FROM read_csv(lake_csv_pattern('gold.jaffle_shop.product_daily_sales'), header = true, all_varchar = true, allow_quoted_nulls = false,
                hive_partitioning = false, allow_empty = getvariable('csv_allow_empty'),
                types = {
                  'snapshot_at': 'TIMESTAMP', 'order_date': 'DATE', 'product_type': 'VARCHAR', 'sku': 'VARCHAR', 'product_name': 'VARCHAR',
                  'items_sold': 'BIGINT', 'item_revenue_cents': 'BIGINT'});
