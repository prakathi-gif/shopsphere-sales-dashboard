"""Prepare the ShopSphere sales data: fix order dates that are earlier than the product's release.

Problem found during data profiling
-----------------------------------
The product list was scraped around June 2023 (the raw delivery estimates read "Get it Fri, Jun 23"),
but the order dates run 2019-2022. So 1,340 orders were for products that did not exist yet,
e.g. an iPhone 14 / Galaxy S23 charger "ordered" in January 2019.

Fix
---
1. Shift every order date forward 3 years (2019-2022 -> 2022-2025). Month and day stay the same,
   so seasonality is unchanged.
2. Any order still dated before its product's release is moved forward whole years
   (same day and month) until it falls after the release. Nothing is deleted.

Usage:  python scripts/prepare_data.py Data/ShopSphere_Sales_Data.xlsx Data/ShopSphere_Sales_Clean.csv
Standard library only.
"""
import csv, datetime as dt, html, re, sys, zipfile
from collections import Counter

SHIFT_YEARS = 3

# Launch dates of models / years that appear in product names (earliest date the product could be sold).
RELEASES = [
    (r"iphone\s*15", dt.date(2023, 9, 22)), (r"iphone\s*14", dt.date(2022, 9, 16)),
    (r"iphone\s*13", dt.date(2021, 9, 24)), (r"iphone\s*12", dt.date(2020, 10, 23)),
    (r"iphone\s*11", dt.date(2019, 9, 20)), (r"iphone\s*se\s*(3|2022|3rd)", dt.date(2022, 3, 18)),
    (r"galaxy\s*s24", dt.date(2024, 1, 31)), (r"galaxy\s*s23|\bs23\b", dt.date(2023, 2, 17)),
    (r"galaxy\s*s22|\bs22\b", dt.date(2022, 2, 25)), (r"galaxy\s*s21", dt.date(2021, 1, 29)),
    (r"galaxy\s*s20", dt.date(2020, 3, 6)),
    (r"z\s*(fold|flip)\s*5", dt.date(2023, 8, 11)), (r"z\s*(fold|flip)\s*4", dt.date(2022, 8, 26)),
    (r"z\s*(fold|flip)\s*3", dt.date(2021, 8, 27)),
    (r"pixel\s*8", dt.date(2023, 10, 12)), (r"pixel\s*7", dt.date(2022, 10, 13)), (r"pixel\s*6", dt.date(2021, 10, 28)),
    (r"airpods\s*pro\s*(2|\(2nd)", dt.date(2022, 9, 23)), (r"apple\s*watch\s*ultra", dt.date(2022, 9, 23)),
    (r"series\s*9", dt.date(2023, 9, 22)), (r"series\s*8", dt.date(2022, 9, 16)),
    (r"\bps5\b|playstation\s*5", dt.date(2020, 11, 12)), (r"xbox\s*series", dt.date(2020, 11, 10)),
    (r"switch\s*oled", dt.date(2021, 10, 8)),
    (r"macbook.*\bm2\b|\bm2\b.*macbook", dt.date(2022, 6, 24)), (r"macbook.*\bm1\b|\bm1\b.*macbook", dt.date(2020, 11, 17)),
    (r"gopro\s*hero\s*12", dt.date(2023, 9, 13)), (r"gopro\s*hero\s*11", dt.date(2022, 9, 14)),
    (r"gopro\s*hero\s*10", dt.date(2021, 9, 16)),
    # a year written in the name ("2023 Newest", "2024 planner") -> not sold before Jan 1 of that year
    (r"\b2024\b", dt.date(2024, 1, 1)), (r"\b2023\b", dt.date(2023, 1, 1)), (r"\b2022\b", dt.date(2022, 1, 1)),
    (r"\b2021\b", dt.date(2021, 1, 1)), (r"\b2020\b", dt.date(2020, 1, 1)),
]
RELEASES = [(re.compile(p), d) for p, d in RELEASES]

def release_date(name):
    t = name.lower()
    hits = [d for p, d in RELEASES if p.search(t)]
    return max(hits) if hits else None

def add_years(d, n):
    try:
        return d.replace(year=d.year + n)
    except ValueError:          # 29 Feb in a non-leap year
        return d.replace(year=d.year + n, day=28)

def read_xlsx(path):
    """Minimal reader for a single-sheet xlsx (shared strings + numbers)."""
    z = zipfile.ZipFile(path)
    shared = [html.unescape(re.sub(r"<[^>]+>", "", s))
              for s in re.findall(r"<si>(.*?)</si>", z.read("xl/sharedStrings.xml").decode("utf-8"), re.S)]
    sheet = z.read("xl/worksheets/sheet1.xml").decode("utf-8")
    for row in re.findall(r"<row [^>]*>(.*?)</row>", sheet, re.S):
        out = []
        for attrs, body in re.findall(r"<c ([^>]*)>(.*?)</c>", row, re.S):
            v = re.search(r"<v>(.*?)</v>", body)
            v = v.group(1) if v else ""
            out.append(shared[int(v)] if 't="s"' in attrs else v)
        yield out

def main(src, dst):
    rows = list(read_xlsx(src))
    header, data = rows[0], rows[1:]
    shifted = moved = 0
    years = Counter()
    with open(dst, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        for r in data:
            order = dt.date(1899, 12, 30) + dt.timedelta(days=int(float(r[5])))   # Excel serial -> date
            order = add_years(order, SHIFT_YEARS); shifted += 1
            rel = release_date(r[1])
            if rel and order < rel:
                while order < rel:
                    order = add_years(order, 1)
                moved += 1
            years[order.year] += 1
            w.writerow(r[:5] + [order.isoformat()])
    print(f"{len(data):,} orders written to {dst}")
    print(f"  all dates shifted +{SHIFT_YEARS} years; {moved} orders moved after their product's release")
    print("  orders per year:", dict(sorted(years.items())))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
