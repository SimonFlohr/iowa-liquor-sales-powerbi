# Iowa Liquor Sales — Power BI & PostgreSQL Analysis

A Power BI and PostgreSQL project analyzing **4.73 million** wholesale liquor order lines (**$801.24M** in sales) across Iowa from **January 2025 through November 2026**. I built it to practice the full workflow from raw CSVs to a clean star schema in SQL, DAX time-intelligence measures, and a two-page executive report saved in `.pbip` format.

![Executive Overview](docs/executive-overview.png)

---

## What the Data Shows (Jan–Nov 2026)

- **Sales dipped slightly (`-1.8%` YoY):** Iowa wholesale orders totaled **$376.4M** (**27M** bottles at **$13.77**/bottle) through November 2026, down from **$383.2M** over the same Jan–Nov stretch in 2025. Both years follow a similar pattern with a clear peak in October; 2026 lagged in Jan–Feb and Apr–May before getting slightly ahead in September and November.
- **Three categories make up 36% of the market:** **American Vodkas** are #1 by a wide margin at **$59.0M** (`15.7%` share, `-1.7%` YoY, `$9.98`/bottle), followed by **Canadian Whiskies** (**$40.8M**, `10.8%`, `+0.9%` YoY) and **Straight Bourbon Whiskies** (**$35.7M**, `9.5%`, `+0.8%` YoY). Smaller categories saw the sharpest growth, including **American Schnapps** (`+10.7%`), **Scotch Whiskies** (`+9.2%`), and **American Cordials & Liqueur** (`+9.0%`).
- **Polk County dominates statewide volume:** At **$88M**, **Polk County** does more than 2.5x the wholesale sales of #2 **Linn** (**$33M**) and #3 **Scott** (**$24M**), followed by **Johnson** (**$22M**) and **Black Hawk** (**$18M**).
- **A handful of suppliers and stores move a huge share:** Two vendors alone — **Diageo Americas** (**$75M**) and **Sazerac Company Inc** (**$72M**) — account for nearly **39%** of all wholesale dollars. The model has **2,418** stores across 2025–2026, and **2,253** of them placed orders in Jan–Nov 2026. The top 10 (led by **Hy-Vee #3 / BDI / Des Moines** at **$12.3M** and **Central City 2** at **$11.8M**) bring in **$55.9M**, or almost **15%** of the Jan–Nov 2026 total.

![Category & Geography](docs/category-geography.png)

---

## How It's Built

### Data & Grain
- **Source:** Public wholesale sales exports from the Iowa Data Hub — [2025](https://data.iowa.gov/catalog/dataset/1262) (`2,490,620` rows, Jan–Dec) and [2026](https://data.iowa.gov/catalog/dataset/1263) (`2,243,625` rows, Jan–Nov).
- **Grain:** Each row is one product line. `invoice_id` is a line key through August 29, 2025, and an order key after that.

### PostgreSQL Star Schema (`sql/`)
Instead of loading 4.7M flat rows straight into Power BI, I staged the raw CSVs into an all-`TEXT` table in PostgreSQL 17, profiled the data for quirks, and reshaped it into a 7-table star schema with enforced foreign keys:

| Table | What it holds | Rows |
|---|---|---:|
| `fact_sales` | Every wholesale order line (with a `sale_line_id` key and `is_return` flag) | 4,734,245 |
| `dim_date` | Full calendar from Jan 1, 2025 through Dec 31, 2026 | 730 |
| `dim_item` | Unique liquor products | 6,236 |
| `dim_store` | Retail stores placing wholesale orders | 2,418 |
| `dim_vendor` | Liquor suppliers and distributors | 259 |
| `dim_county` | All 99 Iowa counties, plus an `UNKNOWN` bucket for missing records | 100 |
| `dim_category` | Spirit categories (vodka, bourbon, tequila, etc.) | 45 |

`sql/04_validate_star_schema.sql` compares the transformed model against raw staging with **0 missing rows** and a **$0.00 dollar difference** (`$801,242,575.15` exact match).

![Star Schema Model](docs/star-schema-model.png)

### Data Quirks I Caught Along the Way
- **A "100th" county in a 99-county state:** `4,210` rows had a `NULL` or blank `county_name`, and `26` rows were missing `category_name`. I mapped them to an explicit `'UNKNOWN'` row in their dimension tables so foreign keys stay intact without dropping real sales.
- **Name drift over time:** `116` stores, `249` items, `4` categories, and `2` vendors had multiple spellings or updated names across 2025–2026. I used `DISTINCT ON` ordered by the most recent order date to keep one clean current record per ID.
- **Returns and duplicate lines:** I kept all `4,156` negative-dollar return rows (flagged with `is_return`). `invoice_id` plus `item_no` is not unique: `3,691` pairs repeat, so every line gets a surrogate `sale_line_id`.
- **`invoice_id` changed meaning during the extract:** While checking my DAX measures, `Avg Order Value` was `$254.29` in 2025 and `$3,216.40` in 2026. SQL showed the grain shift started on September 1, 2025. Through August 29, 2025, `invoice_id` is an 11-digit line key (`INV-78191800001`) with one row per invoice. From September 1, 2025 into September 14, 2026, IDs are 6-digit order keys. 7-digit order keys (`INV-0990155`) start on September 14, 2026. 2025 averages `1.49` rows per invoice; 2026 averages `19.17`. Because of that, I avoided comparing AOV across years and used `Avg Price per Bottle` for YoY unit tracking instead.

### DAX Highlights (`_Measures`)
- **Apples-to-apples YoY (`Sales Prior Year` & `Sales YoY %`):** Since 2026 only runs through Nov 30, comparing it against all 12 months of 2025 creates an invalid `-11.4%` drop. `Sales Prior Year` caps 2025 at `EDATE(LastSaleDate, -12)` (`2025-11-30`) using `CALCULATE`, `SAMEPERIODLASTYEAR`, and `KEEPFILTERS` so the comparison is valid (`-1.8%`).
- **Dynamic category share (`Category Share %`):** Uses `REMOVEFILTERS('public dim_category')` inside `CALCULATE` so category percentages always sum to `100.0%` regardless of the year or county selected.

---

## Repo Layout

```text
├── IowaLiquorSales.pbip                # Power BI Project file
├── IowaLiquorSales.SemanticModel/      # Model relationships, tables & DAX measures
├── IowaLiquorSales.Report/             # Report pages & visuals
├── sql/
│   ├── 01_create_staging.sql           # Raw TEXT staging table
│   ├── 02_data_quality.sql             # Profiling queries
│   ├── 03_build_star_schema.sql        # Star schema tables & transformations
│   └── 04_validate_star_schema.sql     # Row-count & dollar reconciliation
└── docs/                               # Dashboard & model screenshots
```

## Running It Locally

**Prerequisites:** PostgreSQL 17+ and Power BI Desktop (Windows).

1. Download the [2025](https://data.iowa.gov/catalog/dataset/1262) and [2026](https://data.iowa.gov/catalog/dataset/1263) CSV exports from the Iowa Data Hub and unzip them into `data/liquor_2025/` and `data/liquor_2026/` (git-ignored due to file size).
2. Create the database, stage the CSVs, and build + validate the star schema:
   ```bash
   createdb iowa_liquor
   psql -d iowa_liquor -f sql/01_create_staging.sql

   for f in data/liquor_2025/*.csv data/liquor_2026/*.csv; do
     psql -d iowa_liquor -c "\copy raw_sales FROM '$f' WITH (FORMAT csv, HEADER true)"
   done

   psql -d iowa_liquor -f sql/02_data_quality.sql
   psql -d iowa_liquor -f sql/03_build_star_schema.sql
   psql -d iowa_liquor -f sql/04_validate_star_schema.sql
   ```
3. Open `IowaLiquorSales.pbip` in Power BI Desktop, update the PostgreSQL data source to your local server (**Transform data** → **Data source settings**), and click **Refresh**.
