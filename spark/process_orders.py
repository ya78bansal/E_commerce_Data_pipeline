
from pathlib import Path

from pyspark.sql import SparkSession
from pyspark.sql.functions import col, to_timestamp, current_timestamp

# Project paths
PROJECT_ROOT = Path(__file__).resolve().parents[1]

INPUT_PATH = (
    PROJECT_ROOT
    / "data"
    / "raw"
    / "olist_orders_dataset.csv"
)

OUTPUT_PATH = (
    Path.home()
   / "ecommerce-data"
    / "spark_processed"
    / "orders"
)

spark = (
    SparkSession.builder
    .appName("OlistOrdersETL")
    .master("local[2]")
    .getOrCreate()
)

try:
    spark.sparkContext.setLogLevel("ERROR")

    # 1. Extract
    orders = (
        spark.read
        .option("header", True)
        .csv(str(INPUT_PATH))
    )

    print("Raw orders:", orders.count())

    # 2. Transform
    timestamp_columns = [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ]

    for column_name in timestamp_columns:
        orders = orders.withColumn(
            column_name,
            to_timestamp(col(column_name))
        )

    orders = orders.dropDuplicates(["order_id"])

    orders = orders.filter(
        col("order_id").isNotNull()
        & col("customer_id").isNotNull()
    )

    orders = orders.withColumn(
        "processed_at",
        current_timestamp()
    )

    print("Processed orders:", orders.count())
    orders.printSchema()

    # 3. Load into a new Parquet location
    (
        orders.write
        .mode("errorifexists")
        .parquet(str(OUTPUT_PATH))
    )

    print("Parquet saved to:", OUTPUT_PATH)

finally:
    spark.stop()
    