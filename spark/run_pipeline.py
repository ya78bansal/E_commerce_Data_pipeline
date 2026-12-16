
import argparse

from pyspark.sql import SparkSession

from dataset_config import DATASETS
from etl_pipeline import process_dataset


def main():
    parser = argparse.ArgumentParser(
        description="Olist PySpark ETL Pipeline"
    )

    parser.add_argument(
        "--dataset",
        required=True,
        choices=list(DATASETS.keys()) + ["all"]
    )

    args = parser.parse_args()

    spark = (
        SparkSession.builder
        .appName("OlistETLPipeline")
        .master("local[2]")
        .config("spark.sql.ansi.enabled", "true")
        .getOrCreate()
    )

    try:
        spark.sparkContext.setLogLevel("ERROR")

        if args.dataset == "all":
            datasets = list(DATASETS.keys())
        else:
            datasets = [args.dataset]

        completed = []

        for dataset_name in datasets:

            process_dataset(
                spark,
                dataset_name
            )

            completed.append(dataset_name)

        print("\n" + "=" * 60)
        print("ETL PIPELINE SUMMARY")
        print("=" * 60)

        for dataset_name in completed:
            print(f"[SUCCESS] {dataset_name}")

        print(f"\nDatasets requested: {len(datasets)}")
        print(f"Datasets completed: {len(completed)}")
        print("Pipeline execution: SUCCESS")

    finally:
        spark.stop()


if __name__ == "__main__":
    main()
