SELECT
    EXTRACT(YEAR FROM ordered_on::date) AS year,
    COUNT(*)                            AS rows,
    MIN(ordered_on::date)               AS min_date,
    MAX(ordered_on::date)               AS max_date
FROM raw_sales
GROUP BY 1
ORDER BY 1;

SELECT
    COUNT(*) FILTER (WHERE invoice_id IS NULL OR TRIM(invoice_id) = '')       AS missing_invoice,
    COUNT(*) FILTER (WHERE ordered_on IS NULL OR TRIM(ordered_on) = '')       AS missing_date,
    COUNT(*) FILTER (WHERE store_no IS NULL OR TRIM(store_no) = '')           AS missing_store,
    COUNT(*) FILTER (WHERE county_name IS NULL OR TRIM(county_name) = '')     AS missing_county,
    COUNT(*) FILTER (WHERE category_name IS NULL OR TRIM(category_name) = '') AS missing_category,
    COUNT(*) FILTER (WHERE vendor_number IS NULL OR TRIM(vendor_number) = '') AS missing_vendor,
    COUNT(*) FILTER (WHERE item_no IS NULL OR TRIM(item_no) = '')             AS missing_item,
    COUNT(*) FILTER (WHERE sales_dollars IS NULL OR TRIM(sales_dollars) = '') AS missing_dollars
FROM raw_sales;

SELECT COUNT(*) AS duplicate_invoice_item_pairs
FROM (
    SELECT invoice_id, item_no
    FROM raw_sales
    GROUP BY invoice_id, item_no
    HAVING COUNT(*) > 1
) d;

SELECT
    COUNT(*) FILTER (WHERE NULLIF(TRIM(sales_bottles), '')::numeric <= 0) AS non_positive_bottles,
    COUNT(*) FILTER (WHERE NULLIF(TRIM(sales_dollars), '')::numeric <= 0) AS non_positive_dollars,
    MIN(NULLIF(TRIM(sales_dollars), '')::numeric)                         AS min_dollars,
    MAX(NULLIF(TRIM(sales_dollars), '')::numeric)                         AS max_dollars
FROM raw_sales;

SELECT
    COUNT(DISTINCT county_name)              AS distinct_counties_raw,
    COUNT(DISTINCT UPPER(TRIM(county_name))) AS distinct_counties_normalized
FROM raw_sales;

SELECT COUNT(*) AS stores_with_multiple_names
FROM (
    SELECT store_no
    FROM raw_sales
    GROUP BY store_no
    HAVING COUNT(DISTINCT store_name) > 1
) s;

SELECT COUNT(*) AS items_with_multiple_descs
FROM (
    SELECT item_no
    FROM raw_sales
    GROUP BY item_no
    HAVING COUNT(DISTINCT im_desc) > 1
) i;