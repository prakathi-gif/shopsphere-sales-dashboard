-- =====================================================================
-- 02_load_raw.sql
-- Loads the CSV file into raw.raw_sales.
--
-- Run with psql from the project folder (\copy reads the file on your PC):
--   psql -U postgres -d shopsphere -f sql/02_load_raw.sql
-- =====================================================================

TRUNCATE raw.raw_sales;

\copy raw.raw_sales (product_category, product_description, price, reviews, shipment, order_date) FROM 'Data/ShopSphere_Sales_Clean.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- Quick check: how many rows arrived, and what date range
SELECT COUNT(*)        AS rows_loaded,
       MIN(order_date) AS first_order,
       MAX(order_date) AS last_order
FROM raw.raw_sales;
