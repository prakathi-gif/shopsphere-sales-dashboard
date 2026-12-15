# ShopSphere Sales Dashboard (Power BI)

An e-commerce sales analytics project: a **PostgreSQL** database with a star schema, and a **Power BI** dashboard built on top of it. It covers 89,082 orders from 2022 to 2025 across 8 product categories.

**Pipeline:** raw Excel file → Python date fix → PostgreSQL (raw table → cleaning view → star schema) → Power BI

### Sales Overview
![Sales Overview: KPI tiles, monthly and weekly sales, category heat map, top 5 products](images/overview.png)

### Product Insights
![Product Insights: sales by price range, category share, this year vs last year, category table, top 25 products](images/product-insights.png)

## Open it

**1. Build the database** (PostgreSQL). Run these from the project folder:

```
psql -U postgres -c "CREATE DATABASE shopsphere ENCODING 'UTF8' TEMPLATE template0;"
psql -U postgres -d shopsphere -f sql/01_create_tables.sql
psql -U postgres -d shopsphere -f sql/02_load_raw.sql
psql -U postgres -d shopsphere -f sql/03_clean_and_model.sql
psql -U postgres -d shopsphere -f sql/04_data_quality_checks.sql
```

**2. Open the dashboard**
1. Open `ShopSphereSales.pbip` in Power BI Desktop and click **Refresh**.
2. When Power BI asks for credentials, choose **Database** and enter your PostgreSQL username and password.
3. If your database isn't at `localhost`/`shopsphere`, change it under **Transform data → Edit parameters** (`DbServer`, `DbName`).

## Data

The raw data is a public e-commerce dataset from GitHub. I cleaned and date-corrected it for this project.

| File | What it is |
|---|---|
| `Data/ShopSphere_Sales_Data.xlsx` | The raw data, unchanged |
| `Data/ShopSphere_Sales_Clean.csv` | The date-corrected file loaded into PostgreSQL, produced by `scripts/prepare_data.py` |

**Date fix (`scripts/prepare_data.py`).** Profiling showed that the product list was collected around June 2023: the raw delivery estimates read "Get it Fri, Jun 23". The order dates ran from 2019 to 2022, though, so 1,340 orders were for products that weren't released yet, such as a Galaxy S23 charger "ordered" in 2019. The script fixes this in two steps:
1. It shifts every order date forward 3 years, to 2022–2025. Month and day stay the same, so seasonal patterns are unchanged.
2. It moves the 260 orders still dated before their product's release forward by whole years, until they fall after the release.

No orders are deleted. To rebuild the file, run:

```
python scripts/prepare_data.py Data/ShopSphere_Sales_Data.xlsx Data/ShopSphere_Sales_Clean.csv
```

## SQL (PostgreSQL)

| File | What it does | SQL used |
|---|---|---|
| `sql/01_create_tables.sql` | Creates the `raw` table and the star schema (`dim_category`, `dim_product`, `fact_sales`) | `CREATE TABLE`, primary and foreign keys, indexes |
| `sql/02_load_raw.sql` | Loads the CSV into `raw.raw_sales` | `\copy` |
| `sql/03_clean_and_model.sql` | Cleans the data, fills the star schema, and creates the view Power BI reads (`sales.vw_sales_powerbi`) | Views, CTEs, `CASE WHEN`, `JOIN`, `INSERT ... SELECT` |
| `sql/04_data_quality_checks.sql` | 7 checks: no rows lost, no missing values, no broken characters, no orphan records | `COUNT`, `FILTER`, `LEFT JOIN` |
| `sql/05_business_analysis.sql` | 12 business questions, such as category sales vs last year, month-over-month change and top 3 products per category | `GROUP BY`, `HAVING`, CTEs, `RANK()`, `LAG()`, `SUM() OVER()` |

The cleaning is done in SQL, in `sql/03_clean_and_model.sql`:
- trims category names; `"Audio Video "` has a trailing space
- replaces the broken `�` characters and removes hidden control characters
- drops the junk `Shipment` column
- adds a short **product name** and a **price band**

```
dim_category (8 rows)  1 ──< dim_product (69,185 rows)  1 ──< fact_sales (89,082 rows)
```

Power Query only sets the column data types, because SQL does the cleaning.

Each row is one product sold, so **Products Sold** is a row count.

## Model

The model is a star schema with three tables:
- **Sales**: one row per order line.
- **Date**: a calculated calendar, marked as the date table, joined to `Sales[Order Date]`. It has Year, Quarter, Month, Week No and Weekday columns.
- **_Measures**: all the measures, grouped into display folders.

| Folder | Measures |
|---|---|
| 1. Base | Total Sales, Products Sold, Total Reviews, Avg Price, PY Sales |
| 2. KPIs | YTD Sales, QTD Sales, YTD Products Sold, YTD Reviews, YTD Avg Price |
| 3. Prior Year | PYTD Sales, PQTD Sales, PYTD Products Sold, PYTD Reviews, PYTD Avg Price |
| 4. YoY | `<KPI> YoY %` and `<KPI> YoY Label` (for example "▲ 33.5% vs last year") |
| 5. Formatting | YoY colours (green up, red down), Week Color, Heat Color |

## Report pages

**Overview**
- 5 KPI tiles. Each tile has a coloured accent strip and shows the value, a green ▲ or red ▼ comparison with last year, and a monthly trend line.
- **Monthly Sales**: a line chart of this year (blue) vs last year (grey dashed).
- **Weekly Sales**: a column chart. Weeks above the weekly average are highlighted in blue.
- **Sales by Category and Quarter**: a heat map. Brighter blue means higher sales.
- **Top 5 Products by Sales** and **Top 5 Products by Reviews**: bar charts, year to date.

**Product Insights**
- Sales by price band
- Each category's share of sales
- Each category's sales this year vs. last year
- A category performance table with YoY %
- A leaderboard of the top 25 products

Both pages have Year and Category slicers. The Year slicer starts on 2025. Use the page navigator to switch between pages.

## Theme

The custom theme, "ShopSphere Professional", uses dark navy panels, one main blue, grey for last year, and green or red only for up or down. It is stored at `ShopSphereSales.Report/StaticResources/RegisteredResources/ShopSphereDark.json`.

## Glossary

| Term | Meaning |
|---|---|
| Year to Date (YTD) | From Jan 1 of the selected year up to the latest date |
| Quarter to Date (QTD) | From the start of the current quarter up to the latest date |
| vs last year | Compared with the same period one year earlier; ▲ means up, ▼ means down |
