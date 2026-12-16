
-- =====================================================
-- PHASE 7: AUTOMATED DATA QUALITY TESTS
-- =====================================================

-- This script reads the warehouse and source tables.
-- It does not modify existing business data.

DROP TABLE IF EXISTS pg_temp.dq_results;

CREATE TEMP TABLE dq_results (
    test_name TEXT PRIMARY KEY,
    failed_records BIGINT NOT NULL,
    severity TEXT NOT NULL,
    details TEXT
);

-- 1. Fact order count matches source
INSERT INTO dq_results
SELECT 'orders_row_count',
       ABS(
           (SELECT COUNT(*) FROM analytics.fact_orders) -
           (SELECT COUNT(*) FROM public.orders)
       ),
       'critical',
       'Fact orders must match source orders';

-- 2. Fact item count matches source
INSERT INTO dq_results
SELECT 'items_row_count',
       ABS(
           (SELECT COUNT(*) FROM analytics.fact_order_items) -
           (SELECT COUNT(*) FROM public.order_items)
       ),
       'critical',
       'Fact items must match source items';

-- 3. Fact payment count matches source
INSERT INTO dq_results
SELECT 'payments_row_count',
       ABS(
           (SELECT COUNT(*) FROM analytics.fact_payments) -
           (SELECT COUNT(*) FROM public.payments)
       ),
       'critical',
       'Fact payments must match source payments';

-- 4. Fact review count matches source
INSERT INTO dq_results
SELECT 'reviews_row_count',
       ABS(
           (SELECT COUNT(*) FROM analytics.fact_reviews) -
           (SELECT COUNT(*) FROM public.reviews)
       ),
       'critical',
       'Fact reviews must match source reviews';

-- 5. Order primary-key uniqueness
INSERT INTO dq_results
SELECT 'duplicate_order_ids',
       COUNT(*) - COUNT(DISTINCT order_id),
       'critical',
       'Every order_id must be unique'
FROM analytics.fact_orders;

-- 6. Customer identity references
INSERT INTO dq_results
SELECT 'orphan_customer_identities',
       COUNT(*),
       'critical',
       'Every customer must reference an identity'
FROM analytics.dim_customers c
LEFT JOIN analytics.dim_customer_identity i
    ON c.customer_unique_id = i.customer_unique_id
WHERE i.customer_unique_id IS NULL;

-- 7. Missing purchase-date references
INSERT INTO dq_results
SELECT 'missing_purchase_dates',
       COUNT(*),
       'critical',
       'Every order must reference a calendar date'
FROM analytics.fact_orders o
LEFT JOIN analytics.dim_date d
    ON o.purchase_date_key = d.date_key
WHERE d.date_key IS NULL;

-- 8. Negative item monetary values
INSERT INTO dq_results
SELECT 'negative_item_amounts',
       COUNT(*),
       'critical',
       'Price and freight cannot be negative'
FROM analytics.fact_order_items
WHERE price < 0 OR freight_value < 0;

-- 9. Negative payment values
INSERT INTO dq_results
SELECT 'negative_payment_amounts',
       COUNT(*),
       'critical',
       'Payment values cannot be negative'
FROM analytics.fact_payments
WHERE payment_value < 0;

-- 10. Source vs warehouse merchandise total
INSERT INTO dq_results
SELECT 'merchandise_total_difference',
       CASE WHEN
           (SELECT ROUND(SUM(price::NUMERIC), 2)
            FROM public.order_items)
           IS DISTINCT FROM
           (SELECT SUM(price)
            FROM analytics.fact_order_items)
       THEN 1 ELSE 0 END,
       'critical',
       'Source and warehouse merchandise totals differ';

-- 11. Source vs warehouse freight total
INSERT INTO dq_results
SELECT 'freight_total_difference',
       CASE WHEN
           (SELECT ROUND(SUM(freight_value::NUMERIC), 2)
            FROM public.order_items)
           IS DISTINCT FROM
           (SELECT SUM(freight_value)
            FROM analytics.fact_order_items)
       THEN 1 ELSE 0 END,
       'critical',
       'Source and warehouse freight totals differ';

-- 12. Source vs warehouse payment total
INSERT INTO dq_results
SELECT 'payment_total_difference',
       CASE WHEN
           (SELECT ROUND(SUM(payment_value::NUMERIC), 2)
            FROM public.payments)
           IS DISTINCT FROM
           (SELECT SUM(payment_value)
            FROM analytics.fact_payments)
       THEN 1 ELSE 0 END,
       'critical',
       'Source and warehouse payment totals differ';

-- 13. Financial view grain
INSERT INTO dq_results
SELECT 'financial_view_grain',
       COUNT(*) - COUNT(DISTINCT order_id),
       'critical',
       'Financial view must have one row per order'
FROM analytics.vw_order_financials;

-- 14. Order count vs financial view count
INSERT INTO dq_results
SELECT 'financial_view_row_count',
       ABS(
           (SELECT COUNT(*) FROM analytics.fact_orders) -
           (SELECT COUNT(*) FROM analytics.vw_order_financials)
       ),
       'critical',
       'Financial view must contain every order';

-- 15. Missing geolocation references
-- Informational: missing prefixes are known in source.
INSERT INTO dq_results
SELECT 'unmatched_customer_geolocation',
       COUNT(*),
       'warning',
       'Customer ZIP prefix not found in geolocation'
FROM analytics.dim_customers c
LEFT JOIN analytics.dim_geolocation g
    ON c.customer_zip_code_prefix = g.zip_code_prefix
WHERE g.zip_code_prefix IS NULL;

-- 16. Financial mismatch monitoring
INSERT INTO dq_results
SELECT 'financial_mismatched_orders',
       COUNT(*),
       'warning',
       'Item and payment totals differ'
FROM analytics.vw_order_financials
WHERE reconciliation_status = 'mismatched';

-- 17. Delivery timestamp anomaly monitoring
INSERT INTO dq_results
SELECT 'carrier_before_approval',
       COUNT(*),
       'warning',
       'Carrier timestamp precedes approval'
FROM analytics.fact_orders
WHERE carrier_before_approval;

-- =====================================================
-- REPORT RESULTS
-- =====================================================

SELECT
    test_name,
    severity,
    failed_records,
    CASE
        WHEN failed_records = 0 THEN 'PASS'
        WHEN severity = 'warning' THEN 'WARNING'
        ELSE 'FAIL'
    END AS test_status,
    details
FROM dq_results
ORDER BY
    CASE severity
        WHEN 'critical' THEN 1
        ELSE 2
    END,
    test_name;

-- Summary
SELECT
    COUNT(*) AS total_tests,
    COUNT(*) FILTER (
        WHERE severity = 'critical'
          AND failed_records = 0
    ) AS critical_passed,
    COUNT(*) FILTER (
        WHERE severity = 'critical'
          AND failed_records > 0
    ) AS critical_failed,
    COUNT(*) FILTER (
        WHERE severity = 'warning'
          AND failed_records > 0
    ) AS active_warnings
FROM dq_results;

-- Stop the pipeline if critical checks fail.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM dq_results
        WHERE severity = 'critical'
          AND failed_records > 0
    ) THEN
        RAISE EXCEPTION
            'Data quality validation failed';
    END IF;

    RAISE NOTICE
        'All critical data quality checks passed';
END $$;
