
-- ==================================================
-- OLIST DATA WAREHOUSE
-- PHASE 4A: SCHEMA AND DIMENSION TABLES
-- ==================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS analytics;

-- 1. Customer identity: one row per unique person
CREATE TABLE analytics.dim_customer_identity (
    customer_unique_id TEXT PRIMARY KEY
);

-- 2. Customer records: one row per customer_id
CREATE TABLE analytics.dim_customers (
    customer_id TEXT PRIMARY KEY,
    customer_unique_id TEXT NOT NULL
        REFERENCES analytics.dim_customer_identity(
            customer_unique_id
        ),
    customer_zip_code_prefix INTEGER NOT NULL,
    customer_city TEXT NOT NULL,
    customer_state TEXT NOT NULL
);

-- 3. Product dimension
CREATE TABLE analytics.dim_products (
    product_id TEXT PRIMARY KEY,
    category_original TEXT,
    category_english TEXT NOT NULL,
    product_name_length INTEGER,
    product_description_length INTEGER,
    product_photos_qty INTEGER,
    product_weight_g DOUBLE PRECISION,
    product_length_cm DOUBLE PRECISION,
    product_height_cm DOUBLE PRECISION,
    product_width_cm DOUBLE PRECISION,
    has_missing_category BOOLEAN NOT NULL,
    has_invalid_weight BOOLEAN NOT NULL,
    has_invalid_dimensions BOOLEAN NOT NULL
);

-- 4. Seller dimension
CREATE TABLE analytics.dim_sellers (
    seller_id TEXT PRIMARY KEY,
    seller_zip_code_prefix INTEGER NOT NULL,
    seller_city TEXT NOT NULL,
    seller_state TEXT NOT NULL
);

-- 5. Geolocation dimension
-- One curated row per observed ZIP prefix.
CREATE TABLE analytics.dim_geolocation (
    zip_code_prefix INTEGER PRIMARY KEY,
    city TEXT NOT NULL,
    state TEXT NOT NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    source_record_count BIGINT NOT NULL,
    has_multiple_states BOOLEAN NOT NULL,
    has_multiple_cities BOOLEAN NOT NULL
);

-- 6. Calendar date dimension
CREATE TABLE analytics.dim_date (
    date_key INTEGER PRIMARY KEY,
    full_date DATE NOT NULL UNIQUE,
    year INTEGER NOT NULL,
    quarter INTEGER NOT NULL,
    month INTEGER NOT NULL,
    month_name TEXT NOT NULL,
    day_of_month INTEGER NOT NULL,
    day_of_week INTEGER NOT NULL,
    day_name TEXT NOT NULL,
    is_weekend BOOLEAN NOT NULL
);

COMMIT;
