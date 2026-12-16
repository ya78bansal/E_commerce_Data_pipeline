
-- =====================================================
-- OLIST DATA WAREHOUSE
-- PHASE 4B: LOAD DIMENSIONS
-- =====================================================

BEGIN;

-- 1. CUSTOMER IDENTITY
-- Grain: one row per customer_unique_id

INSERT INTO analytics.dim_customer_identity (
    customer_unique_id
)
SELECT DISTINCT
    customer_unique_id
FROM public.customers;


-- 2. CUSTOMERS
-- Grain: one row per customer_id

INSERT INTO analytics.dim_customers (
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state
)
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state
FROM public.customers;


-- 3. PRODUCTS
-- Preserve missing and invalid source values.
-- Add analytical category fallback and quality flags.

INSERT INTO analytics.dim_products (
    product_id,
    category_original,
    category_english,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm,
    has_missing_category,
    has_invalid_weight,
    has_invalid_dimensions
)
SELECT
    p.product_id,
    p.product_category_name,

    COALESCE(
        t.product_category_name_english,
        p.product_category_name,
        'Unknown'
    ) AS category_english,

    p.product_name_length,
    p.product_description_length,
    p.product_photos_qty,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm,

    (p.product_category_name IS NULL)
        AS has_missing_category,

    (
        p.product_weight_g IS NULL
        OR p.product_weight_g <= 0
    ) AS has_invalid_weight,

    (
        p.product_length_cm IS NULL
        OR p.product_height_cm IS NULL
        OR p.product_width_cm IS NULL
        OR p.product_length_cm <= 0
        OR p.product_height_cm <= 0
        OR p.product_width_cm <= 0
    ) AS has_invalid_dimensions

FROM public.products p
LEFT JOIN public.category_translation t
    ON p.product_category_name =
       t.product_category_name;


-- 4. SELLERS
-- Grain: one row per seller_id

INSERT INTO analytics.dim_sellers (
    seller_id,
    seller_zip_code_prefix,
    seller_city,
    seller_state
)
SELECT
    seller_id,
    seller_zip_code_prefix,
    seller_city,
    seller_state
FROM public.sellers;


-- 5. GEOLOCATION
-- Grain: one row per zip_code_prefix
--
-- Representative state/city:
-- Most frequently observed normalized combination.
-- Tie-break by state, then city alphabetically.
--
-- Coordinates:
-- Average coordinates for the selected combination.

WITH normalized_geo AS (
    SELECT
        geolocation_zip_code_prefix AS zip_code_prefix,
        LOWER(TRIM(geolocation_city)) AS city,
        UPPER(TRIM(geolocation_state)) AS state,
        geolocation_lat AS latitude,
        geolocation_lng AS longitude
    FROM public.geolocation
),

location_counts AS (
    SELECT
        zip_code_prefix,
        city,
        state,
        COUNT(*) AS location_count,
        AVG(latitude) AS latitude,
        AVG(longitude) AS longitude
    FROM normalized_geo
    GROUP BY
        zip_code_prefix,
        city,
        state
),

ranked_locations AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY zip_code_prefix
            ORDER BY
                location_count DESC,
                state ASC,
                city ASC
        ) AS location_rank
    FROM location_counts
),

prefix_quality AS (
    SELECT
        zip_code_prefix,
        COUNT(*) AS source_record_count,
        COUNT(DISTINCT state) > 1
            AS has_multiple_states,
        COUNT(DISTINCT city) > 1
            AS has_multiple_cities
    FROM normalized_geo
    GROUP BY zip_code_prefix
)

INSERT INTO analytics.dim_geolocation (
    zip_code_prefix,
    city,
    state,
    latitude,
    longitude,
    source_record_count,
    has_multiple_states,
    has_multiple_cities
)
SELECT
    r.zip_code_prefix,
    r.city,
    r.state,
    r.latitude,
    r.longitude,
    q.source_record_count,
    q.has_multiple_states,
    q.has_multiple_cities
FROM ranked_locations r
JOIN prefix_quality q
    ON r.zip_code_prefix = q.zip_code_prefix
WHERE r.location_rank = 1;


-- 6. DATE DIMENSION
-- Include dates from all source timestamp columns
-- used by the planned warehouse.

WITH date_bounds AS (
    SELECT
        MIN(event_date) AS start_date,
        MAX(event_date) AS end_date
    FROM (
        SELECT order_purchase_timestamp::DATE
            AS event_date FROM public.orders
        UNION ALL
        SELECT order_approved_at::DATE
            FROM public.orders
        UNION ALL
        SELECT order_delivered_carrier_date::DATE
            FROM public.orders
        UNION ALL
        SELECT order_delivered_customer_date::DATE
            FROM public.orders
        UNION ALL
        SELECT order_estimated_delivery_date::DATE
            FROM public.orders
        UNION ALL
        SELECT shipping_limit_date::DATE
            FROM public.order_items
        UNION ALL
        SELECT review_creation_date::DATE
            FROM public.reviews
        UNION ALL
        SELECT review_answer_timestamp::DATE
            FROM public.reviews
    ) dates
    WHERE event_date IS NOT NULL
),

calendar AS (
    SELECT
        generate_series(
            start_date,
            end_date,
            INTERVAL '1 day'
        )::DATE AS full_date
    FROM date_bounds
)


INSERT INTO analytics.dim_date (
    date_key,
    full_date,
    year,
    quarter,
    month,
    month_name,
    day_of_month,
    day_of_week,
    day_name,
    is_weekend
)
SELECT
    TO_CHAR(full_date, 'YYYYMMDD')::INTEGER
        AS date_key,

    full_date,

    EXTRACT(YEAR FROM full_date)::INTEGER,
    EXTRACT(QUARTER FROM full_date)::INTEGER,
    EXTRACT(MONTH FROM full_date)::INTEGER,

    TRIM(TO_CHAR(full_date, 'Month')),

    EXTRACT(DAY FROM full_date)::INTEGER,
    EXTRACT(ISODOW FROM full_date)::INTEGER,

    TRIM(TO_CHAR(full_date, 'Day')),

    EXTRACT(ISODOW FROM full_date) IN (6, 7)

FROM calendar;



-- =====================================================
-- VALIDATION
-- =====================================================

-- Expected source-aligned row counts.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM analytics.dim_customer_identity)
       <> (SELECT COUNT(DISTINCT customer_unique_id)
           FROM public.customers)
    OR (SELECT COUNT(*) FROM analytics.dim_customers)
       <> (SELECT COUNT(*) FROM public.customers)
    OR (SELECT COUNT(*) FROM analytics.dim_products)
       <> (SELECT COUNT(*) FROM public.products)
    OR (SELECT COUNT(*) FROM analytics.dim_sellers)
       <> (SELECT COUNT(*) FROM public.sellers)
    OR (SELECT COUNT(*) FROM analytics.dim_geolocation)
       <> (SELECT COUNT(DISTINCT geolocation_zip_code_prefix)
           FROM public.geolocation)
    THEN
        RAISE EXCEPTION
            'Dimension row-count validation failed';
    END IF;
END $$;

COMMIT;


-- Show loaded row counts.
SELECT 'dim_customer_identity' AS table_name,
       COUNT(*) AS row_count
FROM analytics.dim_customer_identity
UNION ALL
SELECT 'dim_customers', COUNT(*)
FROM analytics.dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*)
FROM analytics.dim_products
UNION ALL
SELECT 'dim_sellers', COUNT(*)
FROM analytics.dim_sellers
UNION ALL
SELECT 'dim_geolocation', COUNT(*)
FROM analytics.dim_geolocation
UNION ALL
SELECT 'dim_date', COUNT(*)
FROM analytics.dim_date
ORDER BY table_name;


-- Check product quality flags.
SELECT
    COUNT(*) FILTER (
        WHERE has_missing_category
    ) AS missing_category_count,
    COUNT(*) FILTER (
        WHERE has_invalid_weight
    ) AS invalid_weight_count,
    COUNT(*) FILTER (
        WHERE has_invalid_dimensions
    ) AS invalid_dimensions_count
FROM analytics.dim_products;


-- Check geolocation quality flags.
SELECT
    COUNT(*) FILTER (
        WHERE has_multiple_states
    ) AS multiple_state_prefixes,
    COUNT(*) FILTER (
        WHERE has_multiple_cities
    ) AS multiple_city_prefixes
FROM analytics.dim_geolocation;


-- Check date dimension coverage.
SELECT
    MIN(full_date) AS first_date,
    MAX(full_date) AS last_date,
    COUNT(*) AS total_dates
FROM analytics.dim_date;


-- Check customer identity relationships.
SELECT COUNT(*) AS orphan_customer_identities
FROM analytics.dim_customers c
LEFT JOIN analytics.dim_customer_identity i
    ON c.customer_unique_id = i.customer_unique_id
WHERE i.customer_unique_id IS NULL;


-- Check customer/seller geolocation coverage.
SELECT
    'customers' AS entity,
    COUNT(*) FILTER (
        WHERE g.zip_code_prefix IS NULL
    ) AS unmatched_records
FROM analytics.dim_customers c
LEFT JOIN analytics.dim_geolocation g
    ON c.customer_zip_code_prefix = g.zip_code_prefix

UNION ALL

SELECT
    'sellers' AS entity,
    COUNT(*) FILTER (
        WHERE g.zip_code_prefix IS NULL
    )
FROM analytics.dim_sellers s
LEFT JOIN analytics.dim_geolocation g
    ON s.seller_zip_code_prefix = g.zip_code_prefix;
