
-- =====================================================
-- OLIST DATA WAREHOUSE
-- PHASE 4C: CREATE AND LOAD FACT TABLES
-- Run once against loaded dimension tables
-- =====================================================

BEGIN;

-- 1. ORDERS: one row per order_id
CREATE TABLE analytics.fact_orders (
    order_id TEXT PRIMARY KEY,
    customer_id TEXT NOT NULL
        REFERENCES analytics.dim_customers(customer_id),
    purchase_date_key INTEGER NOT NULL
        REFERENCES analytics.dim_date(date_key),
    order_status TEXT NOT NULL,
    order_purchase_timestamp TIMESTAMP NOT NULL,
    order_approved_at TIMESTAMP,
    order_delivered_carrier_date TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP NOT NULL,
    delivery_days DOUBLE PRECISION,
    delivery_delay_days DOUBLE PRECISION,
    late_delivery BOOLEAN,
    approval_before_purchase BOOLEAN NOT NULL,
    carrier_before_approval BOOLEAN NOT NULL,
    delivery_before_carrier BOOLEAN NOT NULL,
    delivery_before_purchase BOOLEAN NOT NULL,
    missing_delivery_for_delivered_order BOOLEAN NOT NULL
);

-- 2. ORDER ITEMS: one row per (order_id, order_item_id)
CREATE TABLE analytics.fact_order_items (
    order_id TEXT NOT NULL
        REFERENCES analytics.fact_orders(order_id),
    order_item_id INTEGER NOT NULL,
    product_id TEXT NOT NULL
        REFERENCES analytics.dim_products(product_id),
    seller_id TEXT NOT NULL
        REFERENCES analytics.dim_sellers(seller_id),
    shipping_limit_date TIMESTAMP NOT NULL,
    price NUMERIC(14,2) NOT NULL,
    freight_value NUMERIC(14,2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

-- 3. PAYMENTS: one row per (order_id, payment_sequential)
CREATE TABLE analytics.fact_payments (
    order_id TEXT NOT NULL
        REFERENCES analytics.fact_orders(order_id),
    payment_sequential INTEGER NOT NULL,
    payment_type TEXT NOT NULL,
    payment_installments INTEGER NOT NULL,
    payment_value NUMERIC(14,2) NOT NULL,
    is_zero_value BOOLEAN NOT NULL,
    has_zero_installments BOOLEAN NOT NULL,
    PRIMARY KEY (order_id, payment_sequential)
);

-- 4. REVIEWS: one row per (review_id, order_id)
CREATE TABLE analytics.fact_reviews (
    review_id TEXT NOT NULL,
    order_id TEXT NOT NULL
        REFERENCES analytics.fact_orders(order_id),
    review_score INTEGER NOT NULL,
    review_comment_title TEXT,
    review_comment_message TEXT,
    review_creation_date TIMESTAMP,
    review_answer_timestamp TIMESTAMP,
    PRIMARY KEY (review_id, order_id)
);

-- =====================================================
-- LOAD FACTS
-- =====================================================

-- 5. LOAD ORDERS
INSERT INTO analytics.fact_orders (
    order_id,
    customer_id,
    purchase_date_key,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    delivery_days,
    delivery_delay_days,
    late_delivery,
    approval_before_purchase,
    carrier_before_approval,
    delivery_before_carrier,
    delivery_before_purchase,
    missing_delivery_for_delivered_order
)
SELECT
    order_id,
    customer_id,
    TO_CHAR(
        order_purchase_timestamp,
        'YYYYMMDD'
    )::INTEGER,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    delivery_days,
    delivery_delay_days,
    late_delivery,
    COALESCE(
        order_approved_at < order_purchase_timestamp,
        FALSE
    ),
    COALESCE(
        order_delivered_carrier_date < order_approved_at,
        FALSE
    ),
    COALESCE(
        order_delivered_customer_date
            < order_delivered_carrier_date,
        FALSE
    ),
    COALESCE(
        order_delivered_customer_date
            < order_purchase_timestamp,
        FALSE
    ),
    (
        order_status = 'delivered'
        AND order_delivered_customer_date IS NULL
    )
FROM public.orders;


-- 6. LOAD ORDER ITEMS
INSERT INTO analytics.fact_order_items (
    order_id,
    order_item_id,
    product_id,
    seller_id,
    shipping_limit_date,
    price,
    freight_value
)
SELECT
    order_id,
    order_item_id,
    product_id,
    seller_id,
    shipping_limit_date,
    ROUND(price::NUMERIC, 2),
    ROUND(freight_value::NUMERIC, 2)
FROM public.order_items;


-- 7. LOAD PAYMENTS
INSERT INTO analytics.fact_payments (
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    payment_value,
    is_zero_value,
    has_zero_installments
)
SELECT
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    ROUND(payment_value::NUMERIC, 2),
    (payment_value = 0),
    (payment_installments = 0)
FROM public.payments;


-- 8. LOAD REVIEWS
INSERT INTO analytics.fact_reviews (
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp
)
SELECT
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp
FROM public.reviews;


-- =====================================================
-- ASSERT SOURCE ROW COUNTS BEFORE COMMIT
-- =====================================================

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM analytics.fact_orders)
       <> (SELECT COUNT(*) FROM public.orders)
    OR (SELECT COUNT(*) FROM analytics.fact_order_items)
       <> (SELECT COUNT(*) FROM public.order_items)
    OR (SELECT COUNT(*) FROM analytics.fact_payments)
       <> (SELECT COUNT(*) FROM public.payments)
    OR (SELECT COUNT(*) FROM analytics.fact_reviews)
       <> (SELECT COUNT(*) FROM public.reviews)
    THEN
        RAISE EXCEPTION 'Fact row-count validation failed';
    END IF;
END $$;

COMMIT;


-- =====================================================
-- POST-LOAD VALIDATION
-- =====================================================

-- 9. Fact row counts
SELECT 'fact_orders' AS table_name, COUNT(*) AS row_count
FROM analytics.fact_orders
UNION ALL
SELECT 'fact_order_items', COUNT(*)
FROM analytics.fact_order_items
UNION ALL
SELECT 'fact_payments', COUNT(*)
FROM analytics.fact_payments
UNION ALL
SELECT 'fact_reviews', COUNT(*)
FROM analytics.fact_reviews
ORDER BY table_name;


-- 10. Monetary reconciliation
SELECT
    'order_items_price' AS measure,
    ROUND(SUM(price)::NUMERIC, 2) AS amount
FROM analytics.fact_order_items
UNION ALL
SELECT
    'order_items_freight',
    ROUND(SUM(freight_value)::NUMERIC, 2)
FROM analytics.fact_order_items
UNION ALL
SELECT
    'payments_value',
    ROUND(SUM(payment_value)::NUMERIC, 2)
FROM analytics.fact_payments;


-- 11. Payment quality flags
SELECT
    COUNT(*) FILTER (WHERE is_zero_value)
        AS zero_value_payments,
    COUNT(*) FILTER (WHERE has_zero_installments)
        AS zero_installment_payments
FROM analytics.fact_payments;


-- 12. Order timestamp quality flags
SELECT
    COUNT(*) FILTER (WHERE approval_before_purchase)
        AS approval_before_purchase,
    COUNT(*) FILTER (WHERE carrier_before_approval)
        AS carrier_before_approval,
    COUNT(*) FILTER (WHERE delivery_before_carrier)
        AS delivery_before_carrier,
    COUNT(*) FILTER (WHERE delivery_before_purchase)
        AS delivery_before_purchase,
    COUNT(*) FILTER (
        WHERE missing_delivery_for_delivered_order
    ) AS delivered_without_delivery_timestamp
FROM analytics.fact_orders;


-- 13. Orders without payments
SELECT COUNT(*) AS orders_without_payments
FROM analytics.fact_orders o
WHERE NOT EXISTS (
    SELECT 1
    FROM analytics.fact_payments p
    WHERE p.order_id = o.order_id
);


-- 14. Orders with multiple reviews
SELECT
    COUNT(*) AS orders_with_multiple_reviews
FROM (
    SELECT order_id
    FROM analytics.fact_reviews
    GROUP BY order_id
    HAVING COUNT(*) > 1
) r;


-- 15. Validate order-to-date relationships
SELECT COUNT(*) AS missing_purchase_dates
FROM analytics.fact_orders o
LEFT JOIN analytics.dim_date d
    ON o.purchase_date_key = d.date_key
WHERE d.date_key IS NULL;
