DROP TABLE IF EXISTS fact_sales;
DROP TABLE IF EXISTS dim_date, dim_store, dim_county, dim_item, dim_category, dim_vendor;

CREATE TABLE dim_date (
    date_key        DATE PRIMARY KEY,
    year            INT NOT NULL,
    quarter         INT NOT NULL,
    month_num       INT NOT NULL,
    month_name      TEXT NOT NULL,
    year_month      TEXT NOT NULL,
    day_of_week_num INT NOT NULL,
    day_name        TEXT NOT NULL,
    is_weekend      BOOLEAN NOT NULL
);

INSERT INTO dim_date
SELECT
    d::date                              AS date_key,
    EXTRACT(YEAR FROM d)::int            AS year,
    EXTRACT(QUARTER FROM d)::int         AS quarter,
    EXTRACT(MONTH FROM d)::int           AS month_num,
    TO_CHAR(d, 'FMMonth')                AS month_name,
    TO_CHAR(d, 'YYYY-MM')                AS year_month,
    EXTRACT(ISODOW FROM d)::int          AS day_of_week_num,
    TO_CHAR(d, 'FMDay')                  AS day_name,
    EXTRACT(ISODOW FROM d) IN (6, 7)     AS is_weekend
FROM generate_series('2025-01-01'::date, '2026-12-31'::date, '1 day') AS d;

CREATE TABLE dim_county (
    county_name      TEXT PRIMARY KEY,
    county_label     TEXT NOT NULL,
    county_fips_code TEXT
);

INSERT INTO dim_county
SELECT DISTINCT ON (county_key)
    county_key                                                AS county_name,
    INITCAP(county_key)                                       AS county_label,
    NULLIF(TRIM(county_fips_code), '')                        AS county_fips_code
FROM (
    SELECT
        COALESCE(NULLIF(UPPER(TRIM(county_name)), ''), 'UNKNOWN') AS county_key,
        county_fips_code,
        ordered_on::date AS order_dt
    FROM raw_sales
) t
ORDER BY county_key, (NULLIF(TRIM(county_fips_code), '') IS NULL), order_dt DESC;

CREATE TABLE dim_store (
    store_no       TEXT PRIMARY KEY,
    store_name     TEXT NOT NULL,
    store_address  TEXT,
    store_city     TEXT,
    store_zip_code TEXT
);

INSERT INTO dim_store
SELECT DISTINCT ON (TRIM(store_no))
    TRIM(store_no)                                           AS store_no,
    COALESCE(NULLIF(TRIM(store_name), ''), 'UNKNOWN')        AS store_name,
    NULLIF(TRIM(store_address), '')                          AS store_address,
    NULLIF(TRIM(store_city), '')                             AS store_city,
    NULLIF(TRIM(store_zip_code), '')                         AS store_zip_code
FROM raw_sales
ORDER BY TRIM(store_no), ordered_on::date DESC;

CREATE TABLE dim_category (
    category_code TEXT PRIMARY KEY,
    category_name TEXT NOT NULL
);

INSERT INTO dim_category
SELECT DISTINCT ON (cat_key)
    cat_key                                                  AS category_code,
    COALESCE(NULLIF(TRIM(category_name), ''), 'UNKNOWN')     AS category_name
FROM (
    SELECT
        COALESCE(NULLIF(TRIM(category_code), ''), 'UNKNOWN') AS cat_key,
        category_name,
        ordered_on::date AS order_dt
    FROM raw_sales
) t
ORDER BY cat_key, (NULLIF(TRIM(category_name), '') IS NULL), order_dt DESC;

CREATE TABLE dim_vendor (
    vendor_number TEXT PRIMARY KEY,
    vendor_name   TEXT NOT NULL
);

INSERT INTO dim_vendor
SELECT DISTINCT ON (vnd_key)
    vnd_key                                                  AS vendor_number,
    COALESCE(NULLIF(TRIM(vendor_name), ''), 'UNKNOWN')       AS vendor_name
FROM (
    SELECT
        COALESCE(NULLIF(TRIM(vendor_number), ''), 'UNKNOWN') AS vnd_key,
        vendor_name,
        ordered_on::date AS order_dt
    FROM raw_sales
) t
ORDER BY vnd_key, (NULLIF(TRIM(vendor_name), '') IS NULL), order_dt DESC;

CREATE TABLE dim_item (
    item_no          TEXT PRIMARY KEY,
    item_description TEXT NOT NULL,
    pack             INT,
    bottle_volume_ml INT
);

INSERT INTO dim_item
SELECT DISTINCT ON (TRIM(item_no))
    TRIM(item_no)                                            AS item_no,
    COALESCE(NULLIF(TRIM(im_desc), ''), 'UNKNOWN')           AS item_description,
    ROUND(NULLIF(TRIM(pack), '')::numeric)::int              AS pack,
    ROUND(NULLIF(TRIM(bottle_volume_ml), '')::numeric)::int  AS bottle_volume_ml
FROM raw_sales
ORDER BY TRIM(item_no), ordered_on::date DESC;

CREATE TABLE fact_sales (
    sale_line_id        BIGSERIAL PRIMARY KEY,
    invoice_id          TEXT NOT NULL,
    ordered_on          DATE NOT NULL REFERENCES dim_date(date_key),
    store_no            TEXT NOT NULL REFERENCES dim_store(store_no),
    county_name         TEXT NOT NULL REFERENCES dim_county(county_name),
    item_no             TEXT NOT NULL REFERENCES dim_item(item_no),
    category_code       TEXT NOT NULL REFERENCES dim_category(category_code),
    vendor_number       TEXT NOT NULL REFERENCES dim_vendor(vendor_number),
    state_bottle_cost   NUMERIC(10, 2),
    state_bottle_retail NUMERIC(10, 2),
    sales_bottles       INT,
    sales_dollars       NUMERIC(12, 2),
    sales_liters        NUMERIC(12, 2),
    sales_gallons       NUMERIC(12, 2),
    is_return           BOOLEAN NOT NULL
);

INSERT INTO fact_sales (
    invoice_id, ordered_on, store_no, county_name, item_no, category_code, vendor_number,
    state_bottle_cost, state_bottle_retail, sales_bottles, sales_dollars, sales_liters, sales_gallons,
    is_return
)
SELECT
    TRIM(invoice_id),
    ordered_on::date,
    TRIM(store_no),
    COALESCE(NULLIF(UPPER(TRIM(county_name)), ''), 'UNKNOWN'),
    TRIM(item_no),
    COALESCE(NULLIF(TRIM(category_code), ''), 'UNKNOWN'),
    COALESCE(NULLIF(TRIM(vendor_number), ''), 'UNKNOWN'),
    NULLIF(TRIM(state_bottle_cost), '')::numeric(10, 2),
    NULLIF(TRIM(state_bottle_retail), '')::numeric(10, 2),
    ROUND(NULLIF(TRIM(sales_bottles), '')::numeric)::int,
    NULLIF(TRIM(sales_dollars), '')::numeric(12, 2),
    NULLIF(TRIM(sales_liters), '')::numeric(12, 2),
    NULLIF(TRIM(sales_gallons), '')::numeric(12, 2),
    (COALESCE(NULLIF(TRIM(sales_bottles), '')::numeric, 0) <= 0
     OR COALESCE(NULLIF(TRIM(sales_dollars), '')::numeric, 0) <= 0)
FROM raw_sales;