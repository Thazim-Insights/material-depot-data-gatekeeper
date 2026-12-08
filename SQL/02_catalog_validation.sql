USE material_depot_ops;

WITH flags AS (
    SELECT
        sku_id,
        category,
        unit_of_sale,
        listing_status,
        CASE WHEN COUNT(*) OVER (PARTITION BY sku_id) > 1 THEN 1 ELSE 0 END AS duplicate_sku,
        CASE WHEN image_url IS NULL AND listing_status = 'Live' THEN 1 ELSE 0 END AS missing_image_live,
        CASE WHEN unit_price <= 0 THEN 1 ELSE 0 END AS bad_price,
        CASE WHEN stock_qty < 0 THEN 1 ELSE 0 END AS negative_stock,
        CASE WHEN category = 'Tiles' AND unit_of_sale = 'Box'
              AND (coverage_sqft_per_unit IS NULL OR coverage_sqft_per_unit <= 0)
             THEN 1 ELSE 0 END AS tile_missing_coverage,
        CASE WHEN size IS NULL THEN 1 ELSE 0 END AS missing_size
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

SELECT catalog_status, COUNT(*) AS total
FROM validated
GROUP BY catalog_status;
