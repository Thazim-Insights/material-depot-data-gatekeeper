USE material_depot_ops;

DROP TABLE IF EXISTS catalog_validated;

CREATE TABLE catalog_validated AS
WITH flags AS (
    SELECT *,
        CASE WHEN COUNT(*) OVER (PARTITION BY sku_id) > 1 THEN 1 ELSE 0 END AS duplicate_sku,
        CASE WHEN NULLIF(TRIM(image_url), '') IS NULL AND listing_status = 'Live' THEN 1 ELSE 0 END AS missing_image_live,
        CASE WHEN unit_price <= 0 THEN 1 ELSE 0 END AS bad_price,
        CASE WHEN stock_qty < 0 THEN 1 ELSE 0 END AS negative_stock,
        CASE WHEN category = 'Tiles' AND unit_of_sale = 'Box'
              AND (coverage_sqft_per_unit IS NULL OR coverage_sqft_per_unit <= 0)
             THEN 1 ELSE 0 END AS tile_missing_coverage,
        CASE WHEN NULLIF(TRIM(size), '') IS NULL THEN 1 ELSE 0 END AS missing_size
    FROM supplier_catalog
),

validated AS (
    SELECT *,
        CASE WHEN duplicate_sku + missing_image_live + bad_price
                + negative_stock + tile_missing_coverage + missing_size > 0
             THEN 'FAIL' ELSE 'PASS' END AS catalog_status,
        CONCAT_WS(', ',
            CASE WHEN duplicate_sku = 1 THEN 'Duplicate SKU' END,
            CASE WHEN missing_image_live = 1 THEN 'Live listing without image' END,
            CASE WHEN bad_price = 1 THEN 'Zero or negative price' END,
            CASE WHEN negative_stock = 1 THEN 'Negative stock' END,
            CASE WHEN tile_missing_coverage = 1 THEN 'Tile box missing coverage' END,
            CASE WHEN missing_size = 1 THEN 'Missing size' END
        ) AS error_reason
    FROM flags
)

SELECT *,
    CASE WHEN catalog_status = 'FAIL' AND unit_price > 0 AND stock_qty > 0
         THEN unit_price * stock_qty ELSE 0 END AS value_at_risk
FROM validated;

SELECT * FROM catalog_validated;
DESCRIBE catalog_validated;

DROP TABLE IF EXISTS catalog_failure_reasons;

CREATE TABLE catalog_failure_reasons AS
SELECT sku_id, category, supplier_id, listing_status, 'Duplicate SKU' AS reason
  FROM catalog_validated WHERE duplicate_sku = 1
UNION ALL
SELECT sku_id, category, supplier_id, listing_status, 'Live listing without image'
  FROM catalog_validated WHERE missing_image_live = 1
UNION ALL
SELECT sku_id, category, supplier_id, listing_status, 'Zero or negative price'
  FROM catalog_validated WHERE bad_price = 1
UNION ALL
SELECT sku_id, category, supplier_id, listing_status, 'Negative stock'
  FROM catalog_validated WHERE negative_stock = 1
UNION ALL
SELECT sku_id, category, supplier_id, listing_status, 'Tile box missing coverage'
  FROM catalog_validated WHERE tile_missing_coverage = 1
UNION ALL
SELECT sku_id, category, supplier_id, listing_status, 'Missing size'
  FROM catalog_validated WHERE missing_size = 1;

SELECT reason, COUNT(*) FROM catalog_failure_reasons GROUP BY reason;