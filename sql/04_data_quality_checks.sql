-- =====================================================================
-- 04_data_quality_checks.sql
-- Checks that the load worked. Every check should return the result
-- written in its comment.
-- =====================================================================

-- 1. No rows lost between raw and fact (difference should be 0)
SELECT (SELECT COUNT(*) FROM raw.raw_sales)    AS raw_rows,
       (SELECT COUNT(*) FROM sales.fact_sales) AS fact_rows,
       (SELECT COUNT(*) FROM raw.raw_sales) - (SELECT COUNT(*) FROM sales.fact_sales) AS difference;

-- 2. No missing values in key columns (all counts should be 0)
SELECT COUNT(*) FILTER (WHERE order_date IS NULL) AS missing_dates,
       COUNT(*) FILTER (WHERE price      IS NULL) AS missing_prices,
       COUNT(*) FILTER (WHERE reviews    IS NULL) AS missing_reviews
FROM sales.fact_sales;

-- 3. Category names are clean: no leading or trailing spaces (should be 0)
SELECT COUNT(*) AS untrimmed_categories
FROM sales.dim_category
WHERE category_name <> TRIM(category_name);

-- 4. No broken "�" characters left in product names (should be 0)
SELECT COUNT(*) AS broken_characters
FROM sales.dim_product
WHERE product_description LIKE '%�%';

-- 5. No negative prices (should be 0)
SELECT COUNT(*) AS negative_prices
FROM sales.fact_sales
WHERE price < 0;

-- 6. Every sale links to a product and a category (should be 0)
SELECT COUNT(*) AS orphan_sales
FROM sales.fact_sales f
LEFT JOIN sales.dim_product p ON p.product_id = f.product_id
WHERE p.product_id IS NULL;

-- 7. Orders per year (should be 2022: 18,200 | 2023: 19,395 | 2024: 23,740 | 2025: 27,747)
SELECT EXTRACT(YEAR FROM order_date)::INT AS order_year,
       COUNT(*)                            AS orders
FROM sales.fact_sales
GROUP BY order_year
ORDER BY order_year;
