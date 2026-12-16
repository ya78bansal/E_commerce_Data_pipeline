from pathlib import Path
from pyspark.sql import SparkSession
from pyspark.sql.functions import col

OUTPUT_PATH = (
    Path.home()
    / "ecommerce-data"
    / "spark_processed"
    / "orders"
)

spark = (
    SparkSession.builder
    .appName("ValidateOrders")
    .master("local[2]")
    .getOrCreate()
)

try:
    spark.sparkContext.setLogLevel("ERROR")

    orders = spark.read.parquet(str(OUTPUT_PATH))

    total = orders.count()
    unique = orders.select("order_id").distinct().count()

    print("Total orders:", total)
    print("Unique orders:", unique)
    print("Duplicate orders:", total - unique)

    print(
        "Null order IDs:",
        orders.filter(col("order_id").isNull()).count()
    )

    print(
        "Null customer IDs:",
        orders.filter(col("customer_id").isNull()).count()
    )

    print("\nOrder status distribution:")
    orders.groupBy("order_status").count().show()

    print("\nSample records:")
    orders.show(5, truncate=False)

    print("\nSchema:")
    orders.printSchema()

finally:
    spark.stop()