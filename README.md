# ShopSphere Sales Dashboard (Power BI)

An e-commerce sales dashboard built as a Power BI project (PBIP). It covers 89,082 orders from 2022 to 2025 across 8 product categories.

### Sales Overview
![Sales Overview: KPI tiles, monthly and weekly sales, category heat map, top 5 products](images/overview.png)

### Product Insights
![Product Insights: sales by price range, category share, this year vs last year, category table, top 25 products](images/product-insights.png)

## Open it

1. Open `ShopSphereSales.pbip` in Power BI Desktop.
2. Click **Refresh** to load the data. The project doesn't include data until the first refresh.
3. If you move the folder, update the path under **Transform data → Edit parameters → DataFolder**. The path must end with `\`.

## Data

The raw data is a public e-commerce dataset from GitHub. I cleaned and date-corrected it for this project.

| File | What it is |
|---|---|
| `Data/ShopSphere_Sales_Data.xlsx` | The raw data, unchanged |
| `Data/ShopSphere_Sales_Clean.csv` | The file Power BI loads, produced by `scripts/prepare_data.py` |

**Date fix (`scripts/prepare_data.py`).** Profiling showed that the product list was collected around June 2023: the raw delivery estimates read "Get it Fri, Jun 23". The order dates ran from 2019 to 2022, though, so 1,340 orders were for products that weren't released yet, such as a Galaxy S23 charger "ordered" in 2019. The script fixes this in two steps:
1. It shifts every order date forward 3 years, to 2022–2025. Month and day stay the same, so seasonal patterns are unchanged.
2. It moves the 260 orders still dated before their product's release forward by whole years, until they fall after the release.

No orders are deleted. To rebuild the file, run:

```
python scripts/prepare_data.py Data/ShopSphere_Sales_Data.xlsx Data/ShopSphere_Sales_Clean.csv
```

Power Query then makes these changes when it loads the data:
- renames the columns; the `Number of  reviews` header has a double space
- trims category names; `"Audio Video "` has a trailing space
- replaces the broken `�` characters
- drops the junk `Shipment` column
- adds a short **Product** name, plus **Price Band** and **Price Band Sort** columns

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
