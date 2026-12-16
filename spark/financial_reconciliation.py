
from pathlib import Path

from pyspark.sql import SparkSession
from pyspark.sql import functions as F


PROCESSED_PATH = (
    Path.home()
    / "ecommerce-data"
    / "spark_processed"
)

spark = (
    SparkSession.builder
    .appName("OlistFinancialReconciliation")
    .master("local[2]")
    .getOrCreate()
)

spark.sparkContext.setLogLevel("ERROR")


try:
    orders = spark.read.parquet(
        str(PROCESSED_PATH / "orders")
    )

    items = spark.read.parquet(
        str(PROCESSED_PATH / "order_items")
    )

    payments = spark.read.parquet(
        str(PROCESSED_PATH / "payments")
    )

    # Aggregate order items
    item_totals = items.groupBy("order_id").agg(
        F.count("*").alias("item_count"),
        F.sum("price").alias("total_price"),
        F.sum("freight_value").alias("total_freight")
    )

    item_totals = item_totals.withColumn(
        "expected_payment",
        F.col("total_price") + F.col("total_freight")
    )

    # Aggregate payments
    payment_totals = payments.groupBy("order_id").agg(
        F.count("*").alias("payment_count"),
        F.sum("payment_value").alias("actual_payment")
    )

    # Join aggregated datasets with orders
    reconciliation = (
        orders.select("order_id", "order_status")
        .join(item_totals, "order_id", "left")
        .join(payment_totals, "order_id", "left")
    )

    # Calculate overall payment difference
    reconciliation = reconciliation.withColumn(
        "difference",
        F.coalesce(F.col("actual_payment"), F.lit(0))
        - F.coalesce(F.col("expected_payment"), F.lit(0))
    )

    # NEW: Calculate comparable order difference
    # Only when both items and payments exist
    reconciliation = reconciliation.withColumn(
        "comparable_difference",
        F.when(
            F.col("item_count").isNotNull()
            & F.col("payment_count").isNotNull(),
            F.col("actual_payment")
            - F.col("expected_payment")
        )
    )

    # Classify financial consistency
    reconciliation = reconciliation.withColumn(
        "reconciliation_status",
        F.when(
            F.col("item_count").isNull(),
            "MISSING_ITEMS"
        )
        .when(
            F.col("payment_count").isNull(),
            "MISSING_PAYMENT"
        )
        .when(
            F.col("actual_payment") == F.col("expected_payment"),
            "MATCHED"
        )
        .otherwise("MISMATCHED")
    )

    print("\n=== RECONCILIATION SUMMARY ===\n")

    reconciliation.groupBy(
        "reconciliation_status"
    ).count().orderBy(
        "reconciliation_status"
    ).show(truncate=False)

    print("\n=== FINANCIAL SUMMARY ===\n")

    # UPDATED: Include comparable order difference
    reconciliation.agg(
        F.sum("expected_payment").alias("expected_total"),
        F.sum("actual_payment").alias("actual_total"),
        F.sum("difference").alias("total_difference"),
        F.sum("comparable_difference").alias(
            "comparable_order_difference"
        )
    ).show(truncate=False)

    print("\n=== TOP 10 FINANCIAL MISMATCHES ===\n")

    reconciliation.filter(
        F.col("reconciliation_status") == "MISMATCHED"
    ).orderBy(
        F.abs(F.col("difference")).desc()
    ).select(
        "order_id",
        "order_status",
        "expected_payment",
        "actual_payment",
        "difference"
    ).show(10, truncate=False)

    print("\n=== RECONCILIATION BY ORDER STATUS ===\n")

    reconciliation.groupBy(
        "order_status",
        "reconciliation_status"
    ).count().orderBy(
        "order_status",
        "reconciliation_status"
    ).show(50, truncate=False)

finally:
    spark.stop()
