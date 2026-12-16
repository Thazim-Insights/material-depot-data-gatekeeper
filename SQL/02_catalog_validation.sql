USE material_depot_ops;

DROP TABLE IF EXISTS catalog_validated;

CREATE TABLE catalog_validated AS
WITH flags AS (
    SELECT *,
        ROW_NUMBER() OVER (ORDER BY sku_id, product_name, unit_price) AS catalog_row_id,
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


DROP TABLE IF EXISTS dim_sku;

CREATE TABLE dim_sku AS
SELECT
    sku_id,
    COUNT(*) AS catalog_listings,
    CASE WHEN COUNT(*) > 1 THEN 1 ELSE 0 END AS is_duplicate_sku,
    CASE WHEN COUNT(DISTINCT category) = 1 THEN MIN(category)
         ELSE 'Ambiguous (duplicate SKU)' END AS sku_category,
    CASE WHEN COUNT(DISTINCT supplier_id) = 1 THEN MIN(supplier_id)
         ELSE 'Ambiguous (duplicate SKU)' END AS sku_supplier,
    CASE WHEN SUM(catalog_status = 'FAIL') > 0 THEN 'FAIL' ELSE 'PASS' END AS sku_catalog_status
FROM catalog_validated
GROUP BY sku_id;


DROP TABLE IF EXISTS catalog_failure_reasons;

CREATE TABLE catalog_failure_reasons AS
SELECT catalog_row_id, sku_id, category, supplier_id, listing_status, 'Duplicate SKU' AS reason
  FROM catalog_validated WHERE duplicate_sku = 1
UNION ALL
SELECT catalog_row_id, sku_id, category, supplier_id, listing_status, 'Live listing without image'
  FROM catalog_validated WHERE missing_image_live = 1
UNION ALL
SELECT catalog_row_id, sku_id, category, supplier_id, listing_status, 'Zero or negative price'
  FROM catalog_validated WHERE bad_price = 1
UNION ALL
SELECT catalog_row_id, sku_id, category, supplier_id, listing_status, 'Negative stock'
  FROM catalog_validated WHERE negative_stock = 1
UNION ALL
SELECT catalog_row_id, sku_id, category, supplier_id, listing_status, 'Tile box missing coverage'
  FROM catalog_validated WHERE tile_missing_coverage = 1
UNION ALL
SELECT catalog_row_id, sku_id, category, supplier_id, listing_status, 'Missing size'
  FROM catalog_validated WHERE missing_size = 1;

-- confirmation checks

SELECT COUNT(*) AS total_count,
 COUNT(DISTINCT catalog_row_id) AS distinct_catalog_row_id
FROM catalog_validated;

SELECT
    COUNT(*) AS total_count, 
    SUM(is_duplicate_sku) AS is_duplicate_sku, 
    SUM(sku_catalog_status = 'FAIL')AS catalog_status
FROM dim_sku;

SELECT
    COUNT(*) AS total_count
FROM catalog_failure_reasons;

SELECT 
      catalog_status,
      COUNT(*) AS catalog_status_count
FROM catalog_validated 
GROUP BY catalog_status;