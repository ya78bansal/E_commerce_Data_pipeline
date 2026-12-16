
-- =====================================================
-- PHASE 5A: FINANCIAL RECONCILIATION
-- =====================================================

-- 1. Create one-row-per-order financial view

CREATE OR REPLACE VIEW analytics.vw_order_financials AS
WITH item_totals AS (
    SELECT
        order_id,
        COUNT(*) AS item_count,
        SUM(price) AS item_total,
        SUM(freight_value) AS freight_total,
        SUM(price + freight_value)
            AS order_item_total
    FROM analytics.fact_order_items
    GROUP BY order_id
),
payment_totals AS (
    SELECT
        order_id,
        COUNT(*) AS payment_count,
        SUM(payment_value) AS payment_total
    FROM analytics.fact_payments
    GROUP BY order_id
)
SELECT
    o.order_id,
    o.customer_id,
    o.order_status,
    o.order_purchase_timestamp,
    COALESCE(i.item_count, 0) AS item_count,
    COALESCE(p.payment_count, 0) AS payment_count,

    i.item_total,
    i.freight_total,
    i.order_item_total,
    p.payment_total,

    CASE
        WHEN i.order_id IS NOT NULL
         AND p.order_id IS NOT NULL
        THEN p.payment_total - i.order_item_total
        ELSE NULL
    END AS payment_difference,

    CASE
        WHEN i.order_id IS NULL
            THEN 'missing_items'
        WHEN p.order_id IS NULL
            THEN 'missing_payment'
        WHEN p.payment_total = i.order_item_total
            THEN 'matched'
        ELSE 'mismatched'
    END AS reconciliation_status

FROM analytics.fact_orders o
LEFT JOIN item_totals i
    ON o.order_id = i.order_id
LEFT JOIN payment_totals p
    ON o.order_id = p.order_id;


-- 2. Confirm view grain

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_orders
FROM analytics.vw_order_financials;


-- 3. Reconciliation status distribution

SELECT
    reconciliation_status,
    COUNT(*) AS total_orders
FROM analytics.vw_order_financials
GROUP BY reconciliation_status
ORDER BY total_orders DESC;


-- 4. Total financial difference by status

SELECT
    reconciliation_status,
    COUNT(*) AS orders,
    ROUND(SUM(item_total), 2) AS item_total,
    ROUND(SUM(freight_total), 2) AS freight_total,
    ROUND(SUM(payment_total), 2) AS payment_total,
    ROUND(SUM(payment_difference), 2)
        AS net_difference
FROM analytics.vw_order_financials
GROUP BY reconciliation_status
ORDER BY orders DESC;


-- 5. Largest absolute mismatches

SELECT
    order_id,
    order_status,
    item_count,
    payment_count,
    order_item_total,
    payment_total,
    payment_difference
FROM analytics.vw_order_financials
WHERE reconciliation_status = 'mismatched'
ORDER BY ABS(payment_difference) DESC
LIMIT 20;


-- 6. Mismatch distribution by order status

SELECT
    order_status,
    COUNT(*) AS total_orders,
    COUNT(*) FILTER (
        WHERE reconciliation_status = 'matched'
    ) AS matched_orders,
    COUNT(*) FILTER (
        WHERE reconciliation_status = 'mismatched'
    ) AS mismatched_orders,
    COUNT(*) FILTER (
        WHERE reconciliation_status = 'missing_items'
    ) AS orders_without_items,
    COUNT(*) FILTER (
        WHERE reconciliation_status = 'missing_payment'
    ) AS orders_without_payments
FROM analytics.vw_order_financials
GROUP BY order_status
ORDER BY total_orders DESC;


-- 7. Orders with multiple payments

SELECT
    payment_count,
    COUNT(*) AS total_orders
FROM analytics.vw_order_financials
WHERE payment_count > 1
GROUP BY payment_count
ORDER BY payment_count;


-- 8. Monthly financial comparison

SELECT
    DATE_TRUNC(
        'month',
        order_purchase_timestamp
    )::DATE AS order_month,

    COUNT(*) AS total_orders,

    ROUND(SUM(item_total), 2) AS item_total,

    ROUND(SUM(freight_total), 2)
        AS freight_total,

    ROUND(SUM(payment_total), 2)
        AS payment_total,

    ROUND(SUM(payment_difference), 2)
        AS comparable_order_difference

FROM analytics.vw_order_financials
GROUP BY 1
ORDER BY 1;
