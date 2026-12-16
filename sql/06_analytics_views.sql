
-- =====================================================
-- PHASE 6: ANALYTICS REPORTING VIEWS
-- =====================================================

-- 1. MONTHLY SALES
-- Order-level aggregation avoids item/payment fanout.
-- Recorded payments are not equivalent to net revenue.

CREATE OR REPLACE VIEW analytics.vw_monthly_sales AS
SELECT
    DATE_TRUNC(
        'month',
        order_purchase_timestamp
    )::DATE AS order_month,

    COUNT(*) AS total_orders,

    COUNT(*) FILTER (
        WHERE order_status = 'delivered'
    ) AS delivered_orders,

    COUNT(*) FILTER (
        WHERE order_status = 'canceled'
    ) AS canceled_orders,

    ROUND(
        SUM(COALESCE(item_total, 0)), 2
    ) AS merchandise_value,

    ROUND(
        SUM(COALESCE(freight_total, 0)), 2
    ) AS freight_value,

    ROUND(
        SUM(COALESCE(payment_total, 0)), 2
    ) AS recorded_payment_value,

    ROUND(
        SUM(COALESCE(item_total, 0)) FILTER (
            WHERE order_status = 'delivered'
        ), 2
    ) AS delivered_merchandise_value

FROM analytics.vw_order_financials
GROUP BY 1;


-- 2. DELIVERY PERFORMANCE
-- Only delivered orders with an actual delivery timestamp
-- are eligible for on-time performance metrics.

CREATE OR REPLACE VIEW analytics.vw_delivery_performance AS
SELECT
    order_id,
    customer_id,
    order_purchase_timestamp,
    order_delivered_customer_date,
    order_estimated_delivery_date,

    ROUND(
        (
            EXTRACT(
                EPOCH FROM (
                    order_delivered_customer_date
                    - order_purchase_timestamp
                )
            ) / 86400.0
        )::NUMERIC, 2
    ) AS actual_delivery_days,

    ROUND(
        (
            EXTRACT(
                EPOCH FROM (
                    order_delivered_customer_date
                    - order_estimated_delivery_date
                )
            ) / 86400.0
        )::NUMERIC, 2
    ) AS delivery_delay_days,

    (
        order_delivered_customer_date
        <= order_estimated_delivery_date
    ) AS delivered_on_time,

    carrier_before_approval,
    delivery_before_carrier

FROM analytics.fact_orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;


-- 3. CUSTOMER METRICS
-- Grain: one real customer identity.
-- Purchase totals are order-item merchandise values.
-- These are not net realized revenue.

CREATE OR REPLACE VIEW analytics.vw_customer_metrics AS
SELECT
    c.customer_unique_id,

    COUNT(*) AS total_orders,

    COUNT(*) FILTER (
        WHERE o.order_status = 'delivered'
    ) AS delivered_orders,

    MIN(o.order_purchase_timestamp)
        AS first_order_at,

    MAX(o.order_purchase_timestamp)
        AS last_order_at,

    ROUND(
        SUM(COALESCE(f.item_total, 0)), 2
    ) AS total_merchandise_value,

    ROUND(
        SUM(COALESCE(f.payment_total, 0)), 2
    ) AS total_recorded_payments,

    COUNT(*) > 1 AS is_repeat_customer

FROM analytics.fact_orders o
JOIN analytics.dim_customers c
    ON o.customer_id = c.customer_id
JOIN analytics.vw_order_financials f
    ON o.order_id = f.order_id

GROUP BY c.customer_unique_id;


-- 4. PRODUCT PERFORMANCE
-- Grain: one product.
-- Restrict to delivered orders for fulfilled-item metrics.

CREATE OR REPLACE VIEW analytics.vw_product_performance AS
SELECT
    p.product_id,
    p.category_original,
    p.category_english,

    COUNT(*) AS delivered_units,

    COUNT(DISTINCT i.order_id)
        AS delivered_orders,

    ROUND(SUM(i.price), 2)
        AS delivered_merchandise_value,

    ROUND(SUM(i.freight_value), 2)
        AS associated_freight_value,

    ROUND(AVG(i.price), 2)
        AS average_item_price

FROM analytics.fact_order_items i
JOIN analytics.fact_orders o
    ON i.order_id = o.order_id
JOIN analytics.dim_products p
    ON i.product_id = p.product_id

WHERE o.order_status = 'delivered'

GROUP BY
    p.product_id,
    p.category_original,
    p.category_english;


-- 5. SELLER PERFORMANCE
-- Grain: one seller.
-- Order count uses DISTINCT because a seller can
-- contribute multiple items to the same order.

CREATE OR REPLACE VIEW analytics.vw_seller_performance AS
SELECT
    s.seller_id,
    s.seller_city,
    s.seller_state,

    COUNT(*) AS delivered_units,

    COUNT(DISTINCT i.order_id)
        AS delivered_orders,

    ROUND(SUM(i.price), 2)
        AS delivered_merchandise_value,

    ROUND(SUM(i.freight_value), 2)
        AS associated_freight_value,

    ROUND(AVG(i.price), 2)
        AS average_item_price

FROM analytics.fact_order_items i
JOIN analytics.fact_orders o
    ON i.order_id = o.order_id
JOIN analytics.dim_sellers s
    ON i.seller_id = s.seller_id

WHERE o.order_status = 'delivered'

GROUP BY
    s.seller_id,
    s.seller_city,
    s.seller_state;


-- =====================================================
-- VALIDATION AND SAMPLE ANALYTICS
-- =====================================================

-- 6. Monthly sales: latest 12 purchase months

SELECT *
FROM analytics.vw_monthly_sales
ORDER BY order_month DESC
LIMIT 12;


-- 7. Overall delivery KPIs

SELECT
    COUNT(*) AS delivered_orders_with_dates,

    ROUND(
        AVG(actual_delivery_days), 2
    ) AS avg_delivery_days,

    ROUND(
        AVG(delivery_delay_days), 2
    ) AS avg_delay_days,

    COUNT(*) FILTER (
        WHERE delivered_on_time
    ) AS on_time_orders,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE delivered_on_time
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS on_time_percentage

FROM analytics.vw_delivery_performance;


-- 8. Customer retention overview

SELECT
    COUNT(*) AS unique_customers,

    COUNT(*) FILTER (
        WHERE is_repeat_customer
    ) AS repeat_customers,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE is_repeat_customer
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_customer_percentage,

    ROUND(AVG(total_orders), 2)
        AS average_orders_per_customer

FROM analytics.vw_customer_metrics;


-- 9. Top 10 product categories
-- Product view is at product grain, so SUM is safe.

SELECT
    category_english,
    SUM(delivered_units) AS units_sold,
    SUM(delivered_orders)
        AS product_order_occurrences,
    ROUND(
        SUM(delivered_merchandise_value), 2
    ) AS merchandise_value
FROM analytics.vw_product_performance
GROUP BY category_english
ORDER BY merchandise_value DESC
LIMIT 10;


-- 10. Top 10 sellers

SELECT
    seller_id,
    seller_state,
    delivered_orders,
    delivered_units,
    delivered_merchandise_value
FROM analytics.vw_seller_performance
ORDER BY delivered_merchandise_value DESC
LIMIT 10;


-- 11. Cross-check monthly totals against financial view

WITH monthly_totals AS (
    SELECT
        SUM(merchandise_value)
            AS merchandise_value,
        SUM(freight_value)
            AS freight_value,
        SUM(recorded_payment_value)
            AS payment_value
    FROM analytics.vw_monthly_sales
),
financial_totals AS (
    SELECT
        SUM(item_total) AS merchandise_value,
        SUM(freight_total) AS freight_value,
        SUM(payment_total) AS payment_value
    FROM analytics.vw_order_financials
)
SELECT
    m.merchandise_value - f.merchandise_value
        AS merchandise_difference,
    m.freight_value - f.freight_value
        AS freight_difference,
    m.payment_value - f.payment_value
        AS payment_difference
FROM monthly_totals m
CROSS JOIN financial_totals f;


-- 12. Cross-check delivered item totals
-- against product and seller reporting views.

WITH delivered_items AS (
    SELECT
        COUNT(*) AS item_count,
        SUM(i.price) AS merchandise_value
    FROM analytics.fact_order_items i
    JOIN analytics.fact_orders o
        ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
),
product_totals AS (
    SELECT
        SUM(delivered_units) AS item_count,
        SUM(delivered_merchandise_value)
            AS merchandise_value
    FROM analytics.vw_product_performance
),
seller_totals AS (
    SELECT
        SUM(delivered_units) AS item_count,
        SUM(delivered_merchandise_value)
            AS merchandise_value
    FROM analytics.vw_seller_performance
)
SELECT
    d.item_count - p.item_count
        AS product_item_difference,
    d.merchandise_value - p.merchandise_value
        AS product_value_difference,
    d.item_count - s.item_count
        AS seller_item_difference,
    d.merchandise_value - s.merchandise_value
        AS seller_value_difference
FROM delivered_items d
CROSS JOIN product_totals p
CROSS JOIN seller_totals s;
