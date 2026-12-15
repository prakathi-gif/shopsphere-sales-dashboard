-- =====================================================================
-- 01_create_tables.sql
-- Creates the schemas and tables for the ShopSphere sales database.
--
--   raw    schema : the data exactly as it arrives from the CSV file
--   sales  schema : the cleaned star schema (dimensions + fact table)
--
-- Run in the "shopsphere" database. Safe to re-run: it drops and recreates.
-- =====================================================================

DROP SCHEMA IF EXISTS sales CASCADE;
DROP SCHEMA IF EXISTS raw CASCADE;

CREATE SCHEMA raw;
CREATE SCHEMA sales;

-- ---------------------------------------------------------------------
-- Raw table: same columns as Data/ShopSphere_Sales_Clean.csv
-- ---------------------------------------------------------------------
CREATE TABLE raw.raw_sales (
    product_category    TEXT,
    product_description TEXT,
    price               NUMERIC(10, 2),
    reviews             INTEGER,
    shipment            TEXT,
    order_date          DATE
);

-- ---------------------------------------------------------------------
-- Star schema
--   dim_category  1 ──< dim_product  1 ──< fact_sales
-- ---------------------------------------------------------------------
CREATE TABLE sales.dim_category (
    category_id   SERIAL PRIMARY KEY,
    category_name TEXT NOT NULL UNIQUE
);

CREATE TABLE sales.dim_product (
    product_id          SERIAL PRIMARY KEY,
    product_name        TEXT NOT NULL,          -- short, chart-friendly name
    product_description TEXT NOT NULL,          -- full name from the source
    category_id         INTEGER NOT NULL REFERENCES sales.dim_category (category_id),
    UNIQUE (product_description, category_id)
);

CREATE TABLE sales.fact_sales (
    sale_id         SERIAL PRIMARY KEY,
    product_id      INTEGER NOT NULL REFERENCES sales.dim_product (product_id),
    order_date      DATE NOT NULL,
    price           NUMERIC(10, 2) NOT NULL,
    reviews         INTEGER NOT NULL,
    price_band      TEXT NOT NULL,
    price_band_sort INTEGER NOT NULL
);

-- Indexes on the columns used most for joins and filters
CREATE INDEX idx_fact_sales_order_date ON sales.fact_sales (order_date);
CREATE INDEX idx_fact_sales_product_id ON sales.fact_sales (product_id);
CREATE INDEX idx_dim_product_category  ON sales.dim_product (category_id);
