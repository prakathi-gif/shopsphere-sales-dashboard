-- =====================================================================
-- 03_clean_and_model.sql
-- Cleans the raw data and fills the star schema.
--
-- Cleaning rules (the same problems found during data profiling):
--   * category names have trailing spaces        -> TRIM
--   * product names contain broken characters "�" -> replace with "-"
--   * hidden control characters                  -> removed
--   * product names are very long                -> short product_name for charts
--   * the Shipment column is junk                -> not carried over
-- =====================================================================

-- ---------------------------------------------------------------------
-- Step 1: a cleaned view over the raw table
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW raw.vw_clean_sales AS
WITH cleaned AS (
    SELECT
        TRIM(product_category)                                        AS category_name,
        TRIM(REGEXP_REPLACE(
                 REPLACE(product_description, '�', '-'),             -- broken character
                 '[[:cntrl:]]', '', 'g'))                             AS product_description,
        price,
        reviews,
        order_date
    FROM raw.raw_sales
    WHERE order_date IS NOT NULL
      AND product_description IS NOT NULL
      AND TRIM(product_description) <> ''
),
named AS (
    SELECT
        c.*,
        -- short name = text before the first separator ( ,  -  |  (  ;  : )
        TRIM(REGEXP_REPLACE(c.product_description, '(,| - | \| | – | — |\(|;|:).*$', '')) AS first_part
    FROM cleaned c
)
SELECT
    category_name,
    product_description,
    CASE
        WHEN LENGTH(base_name) > 45 THEN LEFT(base_name, 44) || '…'
        ELSE base_name
    END AS product_name,
    price,
    reviews,
    order_date,
    CASE
        WHEN price < 25  THEN 'Under $25'
        WHEN price < 50  THEN '$25 - $50'
        WHEN price < 100 THEN '$50 - $100'
        WHEN price < 250 THEN '$100 - $250'
        WHEN price < 500 THEN '$250 - $500'
        ELSE '$500+'
    END AS price_band,
    CASE
        WHEN price < 25  THEN 1
        WHEN price < 50  THEN 2
        WHEN price < 100 THEN 3
        WHEN price < 250 THEN 4
        WHEN price < 500 THEN 5
        ELSE 6
    END AS price_band_sort
FROM (
    SELECT n.*,
           CASE WHEN LENGTH(n.first_part) < 4 THEN n.product_description ELSE n.first_part END AS base_name
    FROM named n
) x;

-- ---------------------------------------------------------------------
-- Step 2: fill the dimension tables
-- ---------------------------------------------------------------------
TRUNCATE sales.fact_sales, sales.dim_product, sales.dim_category RESTART IDENTITY;

INSERT INTO sales.dim_category (category_name)
SELECT DISTINCT category_name
FROM raw.vw_clean_sales
ORDER BY category_name;

INSERT INTO sales.dim_product (product_name, product_description, category_id)
SELECT DISTINCT
       v.product_name,
       v.product_description,
       c.category_id
FROM raw.vw_clean_sales v
JOIN sales.dim_category c ON c.category_name = v.category_name;

-- ---------------------------------------------------------------------
-- Step 3: fill the fact table (one row per product sold)
-- ---------------------------------------------------------------------
INSERT INTO sales.fact_sales (product_id, order_date, price, reviews, price_band, price_band_sort)
SELECT p.product_id,
       v.order_date,
       v.price,
       v.reviews,
       v.price_band,
       v.price_band_sort
FROM raw.vw_clean_sales v
JOIN sales.dim_category c ON c.category_name = v.category_name
JOIN sales.dim_product  p ON p.product_description = v.product_description
                         AND p.category_id = c.category_id;

-- ---------------------------------------------------------------------
-- Step 4: the view Power BI reads (fact joined to its dimensions)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW sales.vw_sales_powerbi AS
SELECT
    c.category_name       AS "Category",
    p.product_name        AS "Product",
    p.product_description AS "Product Description",
    f.price               AS "Price",
    f.reviews             AS "Reviews",
    f.order_date          AS "Order Date",
    f.price_band          AS "Price Band",
    f.price_band_sort     AS "Price Band Sort"
FROM sales.fact_sales f
JOIN sales.dim_product  p ON p.product_id  = f.product_id
JOIN sales.dim_category c ON c.category_id = p.category_id;

-- Row counts after loading
SELECT 'dim_category' AS table_name, COUNT(*) AS row_count FROM sales.dim_category
UNION ALL
SELECT 'dim_product', COUNT(*) FROM sales.dim_product
UNION ALL
SELECT 'fact_sales', COUNT(*) FROM sales.fact_sales;
