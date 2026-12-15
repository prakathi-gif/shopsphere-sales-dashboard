-- =====================================================================
-- 05_business_analysis.sql
-- Business questions answered with SQL.
-- Each query starts with the question it answers.
--
-- SQL used: SELECT, WHERE, GROUP BY, HAVING, ORDER BY, JOIN, CASE WHEN,
--           CTEs (WITH), and the window functions RANK(), LAG(), SUM() OVER()
-- =====================================================================


-- Q1. What are total sales, products sold and average price for each year?
SELECT EXTRACT(YEAR FROM order_date)::INT AS order_year,
       SUM(price)                         AS total_sales,
       COUNT(*)                           AS products_sold,
       ROUND(AVG(price), 2)               AS avg_price
FROM sales.fact_sales
GROUP BY order_year
ORDER BY order_year;


-- Q2. Which categories sold the most in 2025?
SELECT c.category_name,
       SUM(f.price) AS total_sales,
       COUNT(*)     AS products_sold
FROM sales.fact_sales f
JOIN sales.dim_product  p ON p.product_id  = f.product_id
JOIN sales.dim_category c ON c.category_id = p.category_id
WHERE f.order_date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY c.category_name
ORDER BY total_sales DESC;


-- Q3. How did each category do in 2025 compared with 2024?
SELECT c.category_name,
       SUM(CASE WHEN EXTRACT(YEAR FROM f.order_date) = 2025 THEN f.price ELSE 0 END) AS sales_2025,
       SUM(CASE WHEN EXTRACT(YEAR FROM f.order_date) = 2024 THEN f.price ELSE 0 END) AS sales_2024,
       ROUND(
           100.0 * (SUM(CASE WHEN EXTRACT(YEAR FROM f.order_date) = 2025 THEN f.price ELSE 0 END)
                  - SUM(CASE WHEN EXTRACT(YEAR FROM f.order_date) = 2024 THEN f.price ELSE 0 END))
           / NULLIF(SUM(CASE WHEN EXTRACT(YEAR FROM f.order_date) = 2024 THEN f.price ELSE 0 END), 0)
       , 1) AS change_pct
FROM sales.fact_sales f
JOIN sales.dim_product  p ON p.product_id  = f.product_id
JOIN sales.dim_category c ON c.category_id = p.category_id
GROUP BY c.category_name
ORDER BY sales_2025 DESC;


-- Q4. Which categories had lower sales in 2025 than in 2024?   (CTE + HAVING)
WITH yearly AS (
    SELECT c.category_name,
           EXTRACT(YEAR FROM f.order_date)::INT AS order_year,
           SUM(f.price)                         AS total_sales
    FROM sales.fact_sales f
    JOIN sales.dim_product  p ON p.product_id  = f.product_id
    JOIN sales.dim_category c ON c.category_id = p.category_id
    GROUP BY c.category_name, order_year
)
SELECT category_name,
       SUM(CASE WHEN order_year = 2024 THEN total_sales ELSE 0 END) AS sales_2024,
       SUM(CASE WHEN order_year = 2025 THEN total_sales ELSE 0 END) AS sales_2025
FROM yearly
GROUP BY category_name
HAVING SUM(CASE WHEN order_year = 2025 THEN total_sales ELSE 0 END)
     < SUM(CASE WHEN order_year = 2024 THEN total_sales ELSE 0 END)
ORDER BY category_name;


-- Q5. What were monthly sales in 2025, and how much did each month change
--     from the month before?   (LAG)
WITH monthly AS (
    SELECT DATE_TRUNC('month', order_date)::DATE AS month_start,
           SUM(price)                           AS total_sales
    FROM sales.fact_sales
    WHERE order_date BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY month_start
)
SELECT TO_CHAR(month_start, 'Mon YYYY')            AS month,
       total_sales,
       LAG(total_sales) OVER (ORDER BY month_start) AS previous_month,
       ROUND(100.0 * (total_sales - LAG(total_sales) OVER (ORDER BY month_start))
             / NULLIF(LAG(total_sales) OVER (ORDER BY month_start), 0), 1) AS change_pct
FROM monthly
ORDER BY month_start;


-- Q6. What is the running total of sales through 2025, month by month?   (SUM OVER)
WITH monthly AS (
    SELECT DATE_TRUNC('month', order_date)::DATE AS month_start,
           SUM(price)                           AS total_sales
    FROM sales.fact_sales
    WHERE order_date BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY month_start
)
SELECT TO_CHAR(month_start, 'Mon YYYY')            AS month,
       total_sales,
       SUM(total_sales) OVER (ORDER BY month_start) AS sales_year_to_date
FROM monthly
ORDER BY month_start;


-- Q7. What were sales by quarter for each category in 2025?
SELECT c.category_name,
       SUM(CASE WHEN EXTRACT(QUARTER FROM f.order_date) = 1 THEN f.price ELSE 0 END) AS q1,
       SUM(CASE WHEN EXTRACT(QUARTER FROM f.order_date) = 2 THEN f.price ELSE 0 END) AS q2,
       SUM(CASE WHEN EXTRACT(QUARTER FROM f.order_date) = 3 THEN f.price ELSE 0 END) AS q3,
       SUM(CASE WHEN EXTRACT(QUARTER FROM f.order_date) = 4 THEN f.price ELSE 0 END) AS q4,
       SUM(f.price)                                                                  AS total
FROM sales.fact_sales f
JOIN sales.dim_product  p ON p.product_id  = f.product_id
JOIN sales.dim_category c ON c.category_id = p.category_id
WHERE f.order_date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY c.category_name
ORDER BY total DESC;


-- Q8. What were the top 5 products by sales in 2025?
SELECT p.product_name,
       c.category_name,
       SUM(f.price) AS total_sales,
       COUNT(*)     AS products_sold
FROM sales.fact_sales f
JOIN sales.dim_product  p ON p.product_id  = f.product_id
JOIN sales.dim_category c ON c.category_id = p.category_id
WHERE f.order_date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY p.product_name, c.category_name
ORDER BY total_sales DESC
LIMIT 5;


-- Q9. What were the top 5 products by reviews in 2025?
SELECT p.product_name,
       c.category_name,
       SUM(f.reviews) AS total_reviews
FROM sales.fact_sales f
JOIN sales.dim_product  p ON p.product_id  = f.product_id
JOIN sales.dim_category c ON c.category_id = p.category_id
WHERE f.order_date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY p.product_name, c.category_name
ORDER BY total_reviews DESC
LIMIT 5;


-- Q10. What are the top 3 products in each category for 2025?   (RANK + CTE)
WITH product_sales AS (
    SELECT c.category_name,
           p.product_name,
           SUM(f.price) AS total_sales
    FROM sales.fact_sales f
    JOIN sales.dim_product  p ON p.product_id  = f.product_id
    JOIN sales.dim_category c ON c.category_id = p.category_id
    WHERE f.order_date BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY c.category_name, p.product_name
),
ranked AS (
    SELECT category_name,
           product_name,
           total_sales,
           RANK() OVER (PARTITION BY category_name ORDER BY total_sales DESC) AS sales_rank
    FROM product_sales
)
SELECT category_name, sales_rank, product_name, total_sales
FROM ranked
WHERE sales_rank <= 3
ORDER BY category_name, sales_rank;


-- Q11. Which price range brings in the most sales, and what share of the total?   (SUM OVER)
SELECT price_band,
       SUM(price)                                            AS total_sales,
       COUNT(*)                                              AS products_sold,
       ROUND(100.0 * SUM(price) / SUM(SUM(price)) OVER (), 1) AS share_of_sales_pct
FROM sales.fact_sales
WHERE order_date BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY price_band, price_band_sort
ORDER BY price_band_sort;


-- Q12. Which weeks of 2025 had sales above the weekly average?   (CTE + subquery)
WITH weekly AS (
    SELECT EXTRACT(WEEK FROM order_date)::INT AS week_no,
           SUM(price)                         AS total_sales
    FROM sales.fact_sales
    WHERE order_date BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY week_no
)
SELECT week_no,
       total_sales,
       ROUND((SELECT AVG(total_sales) FROM weekly), 2) AS weekly_average
FROM weekly
WHERE total_sales > (SELECT AVG(total_sales) FROM weekly)
ORDER BY week_no;
