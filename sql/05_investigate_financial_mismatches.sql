
-- ==================================================
-- PHASE 5B: FINANCIAL MISMATCH INVESTIGATION
-- ==================================================

-- 1. Mismatch direction and magnitude

SELECT
    CASE
        WHEN payment_difference > 0
            THEN 'payment_greater'
        WHEN payment_difference < 0
            THEN 'items_greater'
        ELSE 'equal'
    END AS difference_direction,

    COUNT(*) AS orders,
    ROUND(SUM(payment_difference), 2)
        AS net_difference,
    ROUND(SUM(ABS(payment_difference)), 2)
        AS absolute_difference,
    ROUND(AVG(ABS(payment_difference)), 2)
        AS avg_absolute_difference

FROM analytics.vw_order_financials
WHERE reconciliation_status = 'mismatched'
GROUP BY 1
ORDER BY orders DESC;


-- 2. Largest 20 mismatches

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


-- 3. Mismatches by payment method

SELECT
    p.payment_type,
    COUNT(DISTINCT p.order_id)
        AS affected_orders,
    COUNT(*) AS payment_records,
    ROUND(SUM(p.payment_value), 2)
        AS payment_value
FROM analytics.fact_payments p
JOIN analytics.vw_order_financials f
    ON p.order_id = f.order_id
WHERE f.reconciliation_status = 'mismatched'
GROUP BY p.payment_type
ORDER BY affected_orders DESC;


-- 4. Compare single-payment and multi-payment orders

SELECT
    CASE
        WHEN payment_count = 1
            THEN 'single_payment'
        ELSE 'multiple_payments'
    END AS payment_group,
    COUNT(*) AS total_orders,
    COUNT(*) FILTER (
        WHERE reconciliation_status = 'mismatched'
    ) AS mismatched_orders,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE reconciliation_status = 'mismatched'
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS mismatch_percentage
FROM analytics.vw_order_financials
WHERE payment_count > 0
  AND item_count > 0
GROUP BY 1
ORDER BY 1;


-- 5. Check for source-to-warehouse money differences

WITH source_items AS (
    SELECT
        ROUND(SUM(price::NUMERIC), 2) AS price_total,
        ROUND(SUM(freight_value::NUMERIC), 2)
            AS freight_total
    FROM public.order_items
),
warehouse_items AS (
    SELECT
        SUM(price) AS price_total,
        SUM(freight_value) AS freight_total
    FROM analytics.fact_order_items
),
source_payments AS (
    SELECT
        ROUND(SUM(payment_value::NUMERIC), 2)
            AS payment_total
    FROM public.payments
),
warehouse_payments AS (
    SELECT
        SUM(payment_value) AS payment_total
    FROM analytics.fact_payments
)
SELECT
    s.price_total - w.price_total
        AS item_price_difference,
    s.freight_total - w.freight_total
        AS freight_difference,
    sp.payment_total - wp.payment_total
        AS payment_difference
FROM source_items s
CROSS JOIN warehouse_items w
CROSS JOIN source_payments sp
CROSS JOIN warehouse_payments wp;


-- 6. Inspect the missing-payment order

SELECT
    order_id,
    order_status,
    order_purchase_timestamp,
    item_count,
    order_item_total,
    payment_total
FROM analytics.vw_order_financials
WHERE reconciliation_status = 'missing_payment';


-- 7. Missing-item orders by status and payment total

SELECT
    order_status,
    COUNT(*) AS orders,
    ROUND(SUM(payment_total), 2)
        AS payment_total
FROM analytics.vw_order_financials
WHERE reconciliation_status = 'missing_items'
GROUP BY order_status
ORDER BY orders DESC;
