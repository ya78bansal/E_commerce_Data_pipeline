
from pathlib import Path

from pyspark.sql import SparkSession
from pyspark.sql import functions as F

from dataset_config import DATASETS


PROCESSED_PATH = (
    Path.home()
    / "ecommerce-data"
    / "spark_processed"
)

spark = (
    SparkSession.builder
    .appName("OlistDataQuality")
    .master("local[2]")
    .getOrCreate()
)

spark.sparkContext.setLogLevel("ERROR")

results = []


def check(name, actual, expected):
    passed = actual == expected

    results.append(passed)

    status = "PASS" if passed else "FAIL"

    print(
        f"[{status}] {name} | "
        f"Actual: {actual} | Expected: {expected}"
    )


def check_foreign_key(
    child, parent, column, name
):
    orphan_count = (
        child.join(
            parent.select(column).distinct(),
            on=column,
            how="left_anti"
        )
        .count()
    )

    check(name, orphan_count, 0)


try:
    datasets = {}

    print("\n=== DATASET RECORD COUNTS ===\n")

    total_records = 0

    for name, config in DATASETS.items():

        path = PROCESSED_PATH / name

        if not path.is_dir():
            raise FileNotFoundError(path)

        df = spark.read.parquet(str(path))

        datasets[name] = df

        actual_rows = df.count()

        total_records += actual_rows

        check(
            f"{name} row count",
            actual_rows,
            config["expected_rows"]
        )

    print("\nTotal records:", total_records)

    print("\n=== REFERENTIAL INTEGRITY ===\n")

    check_foreign_key(
        datasets["orders"],
        datasets["customers"],
        "customer_id",
        "Orders without customers"
    )

    check_foreign_key(
        datasets["order_items"],
        datasets["orders"],
        "order_id",
        "Items without orders"
    )

    check_foreign_key(
        datasets["order_items"],
        datasets["products"],
        "product_id",
        "Items without products"
    )

    check_foreign_key(
        datasets["order_items"],
        datasets["sellers"],
        "seller_id",
        "Items without sellers"
    )

    check_foreign_key(
        datasets["payments"],
        datasets["orders"],
        "order_id",
        "Payments without orders"
    )

    check_foreign_key(
        datasets["reviews"],
        datasets["orders"],
        "order_id",
        "Reviews without orders"
    )

    print("\n=== BUSINESS RULE VALIDATION ===\n")

    invalid_scores = datasets["reviews"].filter(
        F.col("review_score").isNull()
        | (~F.col("review_score").between(1, 5))
    ).count()

    check(
        "Invalid review scores",
        invalid_scores,
        0
    )

    invalid_prices = datasets["order_items"].filter(
        F.col("price").isNull()
        | (F.col("price") < 0)
    ).count()

    check(
        "Invalid product prices",
        invalid_prices,
        0
    )

    invalid_freight = datasets["order_items"].filter(
        F.col("freight_value").isNull()
        | (F.col("freight_value") < 0)
    ).count()

    check(
        "Invalid freight values",
        invalid_freight,
        0
    )

    invalid_payments = datasets["payments"].filter(
        F.col("payment_value").isNull()
        | (F.col("payment_value") < 0)
    ).count()

    check(
        "Invalid payment values",
        invalid_payments,
        0
    )

    invalid_coordinates = datasets["geolocation"].filter(
        F.col("geolocation_lat").isNull()
        | F.col("geolocation_lng").isNull()
        | (~F.col("geolocation_lat").between(-90, 90))
        | (~F.col("geolocation_lng").between(-180, 180))
    ).count()

    check(
        "Invalid geolocation coordinates",
        invalid_coordinates,
        0
    )

    print("\n=== FINANCIAL TOTALS ===\n")

    datasets["order_items"].agg(
        F.sum("price").alias("total_item_price"),
        F.sum("freight_value").alias("total_freight")
    ).show(truncate=False)

    datasets["payments"].agg(
        F.sum("payment_value").alias("total_payments")
    ).show(truncate=False)

    print("\n=== VALIDATION SUMMARY ===\n")

    passed = sum(results)
    failed = len(results) - passed

    print("Total checks:", len(results))
    print("Passed:", passed)
    print("Failed:", failed)

    if failed:
        raise SystemExit(1)

finally:
    spark.stop()
