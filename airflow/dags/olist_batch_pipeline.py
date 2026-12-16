
from datetime import timedelta
from pathlib import Path

import pendulum

from airflow.sdk import DAG, task
from airflow.providers.standard.operators.bash import BashOperator
from airflow.providers.standard.operators.empty import EmptyOperator


PROJECT_ROOT = Path("/mnt/e/ecommerce-data-platform")

SPARK_PYTHON = (
    Path.home()
    / ".venvs"
    / "ecommerce"
    / "bin"
    / "python"
)

RAW_PATH = PROJECT_ROOT / "data" / "raw"

REQUIRED_FILES = [
    "olist_orders_dataset.csv",
    "olist_customers_dataset.csv",
    "olist_order_items_dataset.csv",
    "olist_order_payments_dataset.csv",
    "olist_order_reviews_dataset.csv",
    "olist_products_dataset.csv",
    "olist_sellers_dataset.csv",
    "olist_geolocation_dataset.csv",
    "product_category_name_translation.csv",
]

SPARK_ENV = {
    "JAVA_HOME": "/usr/lib/jvm/java-17-openjdk-amd64",
}

DEFAULT_ARGS = {
    "owner": "data-engineering",
    "retries": 2,
    "retry_delay": timedelta(minutes=1),
}


with DAG(
    dag_id="olist_batch_pipeline",
    description="Complete Olist e-commerce batch ETL pipeline",
    start_date=pendulum.datetime(2026, 12, 1, tz="UTC"),
    schedule=None,
    catchup=False,
    max_active_runs=1,
    default_args=DEFAULT_ARGS,
    tags=["olist", "pyspark", "batch", "data-quality"],
) as dag:

    @task
    def validate_source_files():

        missing_files = []

        for filename in REQUIRED_FILES:

            file_path = RAW_PATH / filename

            if not file_path.is_file():
                missing_files.append(filename)
            else:
                print(f"[FOUND] {filename}")

        if missing_files:
            raise FileNotFoundError(
                f"Missing source files: {missing_files}"
            )

        print("All nine source files are available.")

    source_validation = validate_source_files()

    # NEW: Execute the complete PySpark ETL pipeline
    process_all_datasets = BashOperator(
        task_id="process_all_datasets",
        bash_command=(
            f'"{SPARK_PYTHON}" '
            f'"{PROJECT_ROOT}/spark/run_pipeline.py" '
            "--dataset all"
        ),
        cwd=str(PROJECT_ROOT),
        env=SPARK_ENV,
        append_env=True,
        execution_timeout=timedelta(minutes=30),
    )

    # Validate processed datasets
    validate_processed_datasets = BashOperator(
        task_id="validate_processed_datasets",
        bash_command=(
            f'"{SPARK_PYTHON}" '
            f'"{PROJECT_ROOT}/spark/validate_datasets.py"'
        ),
        cwd=str(PROJECT_ROOT),
        env=SPARK_ENV,
        append_env=True,
        execution_timeout=timedelta(minutes=15),
    )

    # Execute financial reconciliation
    financial_reconciliation = BashOperator(
        task_id="financial_reconciliation",
        bash_command=(
            f'"{SPARK_PYTHON}" '
            f'"{PROJECT_ROOT}/spark/financial_reconciliation.py"'
        ),
        cwd=str(PROJECT_ROOT),
        env=SPARK_ENV,
        append_env=True,
        execution_timeout=timedelta(minutes=15),
    )

    pipeline_complete = EmptyOperator(
        task_id="pipeline_complete"
    )

    # Define task dependencies
    (
        source_validation
        >> process_all_datasets
        >> validate_processed_datasets
        >> financial_reconciliation
        >> pipeline_complete
    )
