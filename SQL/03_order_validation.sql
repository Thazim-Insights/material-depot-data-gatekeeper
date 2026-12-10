USE material_depot_ops;

DROP TABLE IF EXISTS orders_validated;

CREATE TABLE orders_validated AS
WITH flags AS (
    SELECT *,
        CASE WHEN order_unit_of_sale IS NULL OR catalog_unit_of_sale IS NULL
                  OR order_unit_of_sale <> catalog_unit_of_sale THEN 1 ELSE 0 END AS unit_mismatch,
        CASE WHEN order_unit_price IS NULL OR catalog_unit_price IS NULL
                  OR order_unit_price <> catalog_unit_price THEN 1 ELSE 0 END AS price_mismatch,
        CASE WHEN available_stock_snapshot >= 0
                  AND ordered_qty > available_stock_snapshot THEN 1 ELSE 0 END AS oversold,
        CASE WHEN available_stock_snapshot < 0 THEN 1 ELSE 0 END AS negative_stock_snapshot,
        CASE WHEN warehouse_sync_status IS NULL
                  OR warehouse_sync_status <> 'Synced' THEN 1 ELSE 0 END AS sync_not_done
    FROM customer_orders
),

validated AS (
    SELECT *,
        CASE WHEN unit_mismatch + price_mismatch + oversold
                + negative_stock_snapshot + sync_not_done > 0
             THEN 'FAIL' ELSE 'PASS' END AS order_status,
        CONCAT_WS(', ',
            CASE WHEN unit_mismatch = 1 THEN 'Unit mismatch with catalog' END,
            CASE WHEN price_mismatch = 1 THEN 'Price mismatch with catalog' END,
            CASE WHEN oversold = 1 THEN 'Oversold (qty above stock)' END,
            CASE WHEN negative_stock_snapshot = 1 THEN 'Negative stock snapshot' END,
            CASE WHEN sync_not_done = 1
                 THEN CONCAT('Warehouse sync ', COALESCE(LOWER(warehouse_sync_status), 'missing')) END
        ) AS error_reason
    FROM flags
)

SELECT *,
    ordered_qty * order_unit_price AS order_value,
    CASE WHEN order_status = 'FAIL'
         THEN ordered_qty * order_unit_price ELSE 0 END AS value_at_risk,
    (order_unit_price - catalog_unit_price) * ordered_qty AS price_variance
FROM validated;

SELECT * FROM orders_validated;
DESCRIBE orders_validated;

DROP TABLE IF EXISTS order_failure_reasons;

CREATE TABLE order_failure_reasons AS
SELECT order_id, order_date, city, customer_type, sku_id, 'Unit mismatch with catalog' AS reason
  FROM orders_validated WHERE unit_mismatch = 1
UNION ALL
SELECT order_id, order_date, city, customer_type, sku_id, 'Price mismatch with catalog'
  FROM orders_validated WHERE price_mismatch = 1
UNION ALL
SELECT order_id, order_date, city, customer_type, sku_id, 'Oversold (qty above stock)'
  FROM orders_validated WHERE oversold = 1
UNION ALL
SELECT order_id, order_date, city, customer_type, sku_id, 'Negative stock snapshot'
  FROM orders_validated WHERE negative_stock_snapshot = 1
UNION ALL
SELECT order_id, order_date, city, customer_type, sku_id,
       CONCAT('Warehouse sync ', COALESCE(LOWER(warehouse_sync_status), 'missing'))
  FROM orders_validated WHERE sync_not_done = 1;