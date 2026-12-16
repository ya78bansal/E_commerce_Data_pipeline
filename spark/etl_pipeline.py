
from pathlib import Path
from uuid import uuid4
import shutil
import fcntl

from pyspark.sql import functions as F
from pyspark import StorageLevel

from dataset_config import DATASETS


PROJECT_ROOT = Path(__file__).resolve().parents[1]

RAW_PATH = PROJECT_ROOT / "data" / "raw"

PROCESSED_PATH = (
    Path.home()
    / "ecommerce-data"
    / "spark_processed"
)


def read_dataset(spark, config):
    input_path = RAW_PATH / config["file"]

    if not input_path.is_file():
        raise FileNotFoundError(input_path)

    return (
        spark.read
        .option("header", True)
        .option("inferSchema", False)
        .option("multiLine", True)
        .option("quote", '"')
        .option("escape", '"')
        .option("mode", "FAILFAST")
        .csv(str(input_path))
    )


def transform_dataset(df, config):
    for column_name, data_type in config["types"].items():
        df = df.withColumn(
            column_name,
            F.col(column_name).cast(data_type)
        )

    df = df.withColumn(
        "processed_at",
        F.current_timestamp()
    )

    return df


def validate_dataset(df, config):
    total_rows = df.count()
    expected_rows = config["expected_rows"]

    print(f"Expected rows: {expected_rows}")
    print(f"Actual rows: {total_rows}")

    if total_rows != expected_rows:
        raise ValueError(
            f"Row count mismatch: "
            f"expected {expected_rows}, got {total_rows}"
        )

    # Validate required columns
    for column_name in config["required_columns"]:
        invalid_count = df.filter(
            F.col(column_name).isNull()
            | (F.trim(F.col(column_name).cast("string")) == "")
        ).count()

        print(f"Invalid {column_name}: {invalid_count}")

        if invalid_count > 0:
            raise ValueError(
                f"Invalid values found in {column_name}"
            )

    # Validate unique or composite keys
    unique_keys = config["unique_keys"]

    if unique_keys:
        unique_count = (
            df.select(*unique_keys)
            .distinct()
            .count()
        )

        duplicate_count = total_rows - unique_count

        print(f"Duplicate keys: {duplicate_count}")

        if duplicate_count > 0:
            raise ValueError(
                f"Duplicate keys found: {unique_keys}"
            )
    else:
        print("Uniqueness check: Not enforced")

    print("Data quality validation: PASSED")

    return total_rows


def validate_existing_output(spark, output_path, config):
    success_file = output_path / "_SUCCESS"

    if not success_file.is_file():
        raise RuntimeError(
            f"Incomplete dataset detected: {output_path}. "
            "Existing data has been preserved."
        )

    existing_df = spark.read.parquet(str(output_path))

    # Normalize equivalent Spark data type names
    type_aliases = {
        "integer": "int",
        "long": "bigint",
        "short": "smallint",
        "byte": "tinyint"
    }

    actual_types = dict(existing_df.dtypes)

    for column_name, expected_type in config["types"].items():

        normalized_type = type_aliases.get(
            expected_type,
            expected_type
        )

        actual_type = actual_types.get(column_name)

        if actual_type != normalized_type:
            raise ValueError(
                f"Schema mismatch for {column_name}: "
                f"expected {normalized_type}, "
                f"got {actual_type}"
            )

    print("Schema validation: PASSED")

    total_rows = validate_dataset(
        existing_df,
        config
    )

    return total_rows

def write_dataset(spark, df, dataset_name, config):
    output_path = PROCESSED_PATH / dataset_name

    # Unique temporary directory for each attempt
    temp_path = (
        PROCESSED_PATH
        / f".{dataset_name}_tmp_{uuid4().hex}"
    )

    try:
        print(f"Writing temporary dataset: {temp_path}")

        (
            df.write
            .mode("errorifexists")
            .option("compression", "snappy")
            .parquet(str(temp_path))
        )

        # Validate the actual written Parquet files
        validate_existing_output(
            spark,
            temp_path,
            config
        )

        # Never overwrite an existing final dataset
        if output_path.exists():
            raise FileExistsError(
                f"Final output already exists: {output_path}"
            )

        # Publish completed dataset
        temp_path.rename(output_path)

        print(f"Parquet saved to: {output_path}")

    finally:
        # Clean up only this attempt's temporary output
        if temp_path.exists():
            shutil.rmtree(temp_path)


def process_dataset(spark, dataset_name):
    if dataset_name not in DATASETS:
        raise ValueError(
            f"Unknown dataset: {dataset_name}"
        )

    config = DATASETS[dataset_name]

    print("\n" + "=" * 60)
    print(f"Processing dataset: {dataset_name}")
    print("=" * 60)

    PROCESSED_PATH.mkdir(
        parents=True,
        exist_ok=True
    )

    output_path = PROCESSED_PATH / dataset_name

    # Prevent concurrent processing of the same dataset
    lock_path = PROCESSED_PATH / f".{dataset_name}.lock"

    with lock_path.open("a") as lock_file:

        fcntl.flock(
            lock_file.fileno(),
            fcntl.LOCK_EX
        )

        try:
            # Idempotent execution for existing datasets
            if output_path.exists():

                print("Existing dataset detected.")
                print("Validating existing output...")

                total_rows = validate_existing_output(
                    spark,
                    output_path,
                    config
                )

                print(
                    f"[REUSED] {dataset_name}: "
                    f"{total_rows} valid records"
                )

                print(
                    "No duplicate processing required."
                )

                return

            # Process a new dataset
            raw_df = read_dataset(spark, config)

            processed_df = transform_dataset(
                raw_df,
                config
            ).persist(StorageLevel.MEMORY_AND_DISK)

            try:
                total_rows = validate_dataset(
                    processed_df,
                    config
                )

                processed_df.printSchema()

                write_dataset(
                    spark,
                    processed_df,
                    dataset_name,
                    config
                )

                print(
                    f"Successfully processed "
                    f"{total_rows} records"
                )

            finally:
                processed_df.unpersist()

        finally:
            fcntl.flock(
                lock_file.fileno(),
                fcntl.LOCK_UN
            )
