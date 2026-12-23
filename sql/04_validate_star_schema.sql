WITH raw_totals AS (
    SELECT
        COUNT(*)                                          AS raw_rows,
        SUM(NULLIF(TRIM(sales_dollars), '')::numeric)     AS raw_dollars
    FROM raw_sales
),
fact_totals AS (
    SELECT
        COUNT(*)           AS fact_rows,
        SUM(sales_dollars) AS fact_dollars
    FROM fact_sales
)
SELECT
    raw_rows,
    fact_rows,
    fact_rows - raw_rows       AS row_diff,
    raw_dollars,
    fact_dollars,
    fact_dollars - raw_dollars AS dollar_diff
FROM raw_totals, fact_totals;

SELECT 'dim_date'     AS table_name, COUNT(*) AS rows FROM dim_date
UNION ALL SELECT 'dim_county',   COUNT(*) FROM dim_county
UNION ALL SELECT 'dim_store',    COUNT(*) FROM dim_store
UNION ALL SELECT 'dim_category', COUNT(*) FROM dim_category
UNION ALL SELECT 'dim_vendor',   COUNT(*) FROM dim_vendor
UNION ALL SELECT 'dim_item',     COUNT(*) FROM dim_item
UNION ALL SELECT 'fact_sales',   COUNT(*) FROM fact_sales;

SELECT
    c.category_name,
    COUNT(*)                        AS line_items,
    SUM(f.sales_dollars)            AS net_sales_dollars
FROM fact_sales f
JOIN dim_category c ON f.category_code = c.category_code
GROUP BY c.category_name
ORDER BY net_sales_dollars DESC
LIMIT 5;