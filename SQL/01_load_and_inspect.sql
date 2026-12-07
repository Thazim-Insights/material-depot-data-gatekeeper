CREATE DATABASE material_depot_ops;
USE material_depot_ops;

CREATE TABLE supplier_catalog(
   sku_id VARCHAR(50),
    product_name VARCHAR(255),
    category VARCHAR(50),
    subcategory VARCHAR(100),
    brand VARCHAR(100),
    supplier_id VARCHAR(50),
    size VARCHAR(100),
    finish VARCHAR(100),
    thickness_or_gsm VARCHAR(50),
    application VARCHAR(100),
    unit_of_sale VARCHAR(50),
    pieces_per_box INT,
    coverage_sqft_per_unit DECIMAL(10,2),
    unit_price DECIMAL(12,2),
    stock_qty INT,
    image_url VARCHAR(255),
    listing_status VARCHAR(50)
);

CREATE TABLE customer_orders (
    order_id VARCHAR(50),
    order_date DATE,
    city VARCHAR(50),
    customer_type VARCHAR(50),
    sku_id VARCHAR(50),
    ordered_qty INT,
    order_unit_of_sale VARCHAR(50),
    catalog_unit_of_sale VARCHAR(50),
    order_unit_price DECIMAL(12,2),
    catalog_unit_price DECIMAL(12,2),
    available_stock_snapshot INT,
    warehouse_sync_status VARCHAR(50),
    fulfillment_status VARCHAR(100)
);



