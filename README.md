# Material Depot Data Gatekeeper

I built this to catch bad catalog and order data before it reaches a customer or the warehouse. CSV files go into MySQL, SQL rules mark every row PASS or FAIL with the reason, and a Power BI report shows what to fix first.

> An independent project inspired by the Product & Operations Analyst job description at Material Depot. The data is synthetic, with errors added on purpose to test the rules. It does not use any company data.

## The problem
A building-materials seller can lose money on small data mistakes: a live product with no image, two products sharing one SKU, an order priced differently from the catalog, or an order that never synced to the warehouse.

## Results

| Area | Checked | Failed | Value at risk |
|---|---|---|---|
| Catalog | 260 rows | 47 (18.1%) | ₹21.08M (stock value) |
| Orders | 2,050 orders | 587 (28.6%) | ₹27.65M (order value) |

- Duplicate SKU is the biggest catalog problem (20 rows).
- Failed warehouse sync is the biggest order problem (209 orders), with another 63 still pending.
- 36 live SKUs are blocked by a failed check.
- 52 orders are marked Delivered but still fail a rule.
- 368 orders are on SKUs that failed the catalog check.

## Dashboard preview
No download needed. These are the report pages.

**Catalog Quality**
![Catalog Quality](dashboard_preview/01_catalog_quality.png)

**Order Sync**
![Order Sync](dashboard_preview/02_order_sync.png)

**How It Works**
![How It Works](dashboard_preview/03_how_it_works.png)

## How it works

```mermaid
flowchart LR
    A[CSV files] --> B[Python loader] --> C[(MySQL)] --> D[SQL validation] --> E[Power BI]
```

Python only loads the files. It does no cleaning. All business rules are in SQL, so they can be read in one place.

## Validation rules

| # | Area | A row fails when |
|---|---|---|
| 1 | Catalog | The SKU ID is on more than one row |
| 2 | Catalog | A live listing has no image |
| 3 | Catalog | Price is zero or negative |
| 4 | Catalog | Stock is negative |
| 5 | Catalog | A tile sold by box has no coverage (sq ft) |
| 6 | Catalog | Size is blank |
| 7 | Orders | Order unit differs from catalog unit |
| 8 | Orders | Order price differs from catalog price |
| 9 | Orders | Ordered quantity is above available stock |
| 10 | Orders | Stock snapshot is negative |
| 11 | Orders | Warehouse sync is not "Synced" |

A row can break more than one rule.

## Data model
Catalog and orders are two fact tables that share one SKU table (`dim_sku`). Orders also link to a date table. Each failure is stored as its own row, so the report can count failures by reason.

![Data model](dashboard_preview/04_model.png)

Duplicate SKU IDs belong to different products, so their category or supplier shows as "Ambiguous" when the rows disagree, instead of picking one.

## Report pages
- **Order Sync:** why orders fail, fail rate by day, city and customer type, and the biggest failed orders.
- **Catalog Quality:** why SKUs fail, health by category, supplier scorecard, and what to fix first.
- **How It Works:** pipeline, rules and model.

## Project structure

```
dataset/     raw CSV files
SQL/         01 tables, 02 catalog checks, 03 order checks, 04 rules list
python/      load_data.py, watcher.py
dashboard/   Material_Depot_Control_Tower.pbix
dashboard_preview/   report screenshots and model picture
```

## Input file format
Column names in the CSV must match the table columns. Keep all of them in every file.

**`supplier_catalog`**
```
sku_id, product_name, category, subcategory, brand, supplier_id, size, finish,
thickness_or_gsm, application, unit_of_sale, pieces_per_box,
coverage_sqft_per_unit, unit_price, stock_qty, image_url, listing_status
```

**`customer_orders`**
```
order_id, order_date (YYYY-MM-DD), city, customer_type, sku_id, ordered_qty,
order_unit_of_sale, catalog_unit_of_sale, order_unit_price, catalog_unit_price,
available_stock_snapshot, warehouse_sync_status, fulfillment_status
```

## How to run
You need MySQL, Python and Power BI Desktop.

1. Install the libraries: `pip install pandas sqlalchemy pymysql watchdog`
2. Run `SQL/01_load_and_inspect.sql` once to create the database and tables.
3. Create `python/db_config.py` with your MySQL login:
   ```python
   HOST = "localhost"
   PORT = 3306
   USER = "root"
   PASSWORD = "your_password"
   DATABASE = "material_depot_ops"
   ```
4. Run everything once: `python python/watcher.py --once`
5. Open the `.pbix` file and click **Refresh**.

To keep it running, use `python python/watcher.py`. When a CSV is added or replaced in `dataset/`, it reloads and revalidates. The file name must contain `supplier_catalog` or `customer_orders`.

## Current scope
- Built and tested on synthetic data, ready to be tried on real exports with the same columns.
- Shows the latest file loaded, which keeps the current fix list clear.
- Power BI updates with one click on **Refresh**.
- Value at risk is an indicator for deciding what to fix first, not an accounting loss.

## What I'm adding next
- **History:** keep every load with its date instead of replacing it, so results can be compared by day, week or month.
- **Trends:** a report page showing whether failures are going down and which suppliers are improving.
- **File check:** reject a file with missing or wrong columns before it touches the existing data.
- **Scheduled refresh:** publish to Power BI Service so no manual click is needed.
