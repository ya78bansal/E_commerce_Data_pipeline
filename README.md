# Olist E-commerce Data Engineering Platform

An end-to-end data engineering portfolio project that transforms Brazilian e-commerce data into validated, analytics-ready datasets and business intelligence insights using PostgreSQL, PySpark, Apache Airflow, Apache Superset, Docker and GitHub Actions.

![Python](https://img.shields.io/badge/Python-3.12-blue) ![Spark](https://img.shields.io/badge/PySpark-4.0.1-orange) ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-blue) ![Airflow](https://img.shields.io/badge/Airflow-3.1.0-green) ![Docker](https://img.shields.io/badge/Docker-Compose-blue) ![Status](https://img.shields.io/badge/Project-In%20Progress-yellow)

## Project overview

The platform uses the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) to demonstrate ingestion, batch processing, dimensional modeling, data quality, financial reconciliation, orchestration, business intelligence and reproducible application execution.

### Key results

| Metric | Result |
|---|---:|
| Source datasets | 9 |
| Source records validated | 1,550,922 |
| Dimension tables | 6 |
| Fact tables | 4 |
| Analytics views | 6 |
| Spark validation checks | 20/20 passed |
| Critical SQL quality checks | 14 passed, 0 failed |
| Automated ETL unit tests | 5 passed |
| Containerized datasets | 9/9 successful |
| Docker output volume | 54.3 MiB approximately |

## Architecture

```mermaid
flowchart TD
    A[Olist raw CSV files] --> B[Python ingestion]
    A --> C[PySpark batch ETL]
    B --> D[PostgreSQL source tables]
    D --> E[Dimensional warehouse]
    E --> F[Analytics views]
    F --> G[Apache Superset dashboards]
    C --> H[Schema and data quality validation]
    H --> I[Snappy Parquet datasets]
    J[Apache Airflow] --> C
    J --> K[Financial reconciliation]
    I --> K
    L[Docker Compose] --> C
    M[GitHub Actions] --> N[Automated ETL tests]
    I -. Planned integration .-> O[S3-compatible object storage]
    O -. Planned warehouse integration .-> E
```

**Current architecture:** PostgreSQL ingestion and Spark processing are separate batch paths. Airflow orchestrates the Spark path; Docker packages the Spark runtime. Direct Spark-to-PostgreSQL loading and object storage integration are planned, not implemented.

## Technology stack

| Technology | Purpose | Status |
|---|---|---|
| Python | Ingestion, validation and automation | Implemented |
| PostgreSQL 17 | Relational warehouse and analytics | Implemented |
| PySpark 4.0.1 / Java 17 | Batch ETL and Parquet processing | Implemented |
| Apache Airflow 3.1.0 | Batch workflow orchestration | Implemented |
| Apache Superset 6.1.0 | Business intelligence | Implemented |
| Docker / Docker Compose | Reproducible Spark runtime | Implemented |
| pytest / GitHub Actions | Automated testing and CI | Implemented |
| S3-compatible storage | Shared data lake | Planned |
| dbt | SQL transformation and modeling | Planned |
| Apache Kafka | Event streaming | Planned |
| Spark Structured Streaming | Stream processing | Planned |

## Source datasets

| Dataset | Rows |
|---|---:|
| Orders | 99,441 |
| Customers | 99,441 |
| Order items | 112,650 |
| Payments | 103,886 |
| Reviews | 99,224 |
| Products | 32,951 |
| Sellers | 3,095 |
| Geolocation | 1,000,163 |
| Category translation | 71 |
| **Total** | **1,550,922** |

Raw data is excluded from Git and Docker build contexts. Obtain the original CSV files from the dataset provider and place them in `data/raw/` without renaming them.

## Repository structure

```text
.
├── .github/workflows/ci.yml
├── airflow/dags/olist_batch_pipeline.py
├── docker/
│   ├── minio/Dockerfile          # Earlier storage experiment
│   └── spark/Dockerfile
├── ingestion/                  # Source loading and validation
├── requirements/
│   ├── ingestion.txt
│   ├── spark.txt
│   ├── airflow.txt
│   └── dev.txt
├── spark/
│   ├── dataset_config.py
│   ├── etl_pipeline.py
│   ├── run_pipeline.py
│   ├── validate_datasets.py
│   └── financial_reconciliation.py
├── sql/                        # Warehouse modeling and quality checks
├── tests/
│   ├── conftest.py
│   └── test_etl_pipeline.py
├── .dockerignore
├── .gitignore
├── docker-compose.yml          # Experimental object storage configuration
├── docker-compose.spark.yml    # Working Spark service
└── README.md
```

## Batch ETL pipeline

The Spark pipeline reads CSV data using dataset-specific configuration, casts columns to appropriate types, adds a processing timestamp, validates required fields and configured keys, and writes Snappy-compressed Parquet files.

```mermaid
flowchart LR
    A[CSV] --> B[Read and transform]
    B --> C[Validate rows and keys]
    C --> D[Temporary Parquet output]
    D --> E[Validate written schema and data]
    E --> F[Publish final dataset]
```

### Reliability and idempotency

- Dataset-specific expected row counts, required fields and uniqueness rules.
- Local `fcntl` file locks serialize processing of the same dataset on a shared compatible filesystem.
- Unique temporary output directories prevent incomplete output from being published as a final dataset.
- Written Parquet is validated before a same-filesystem rename publishes it.
- Existing output is checked for `_SUCCESS`, schema and data quality before reuse.
- All nine datasets were successfully reused on a subsequent Docker run.

This implementation targets static batch datasets. It does not yet detect source changes, provide distributed locks across machines or implement incremental ingestion. Reviews and geolocation intentionally do not enforce uniqueness because their source identifiers are not unique at the chosen grain.

## Data warehouse

The PostgreSQL warehouse uses a dimensional model in the `analytics` schema, with source tables in `public`.

### Dimensions

| Table | Rows | Purpose |
|---|---:|---|
| `dim_customer_identity` | 96,096 | Unique customer identities |
| `dim_customers` | 99,441 | Customer records |
| `dim_date` | 1,314 | Date analysis |
| `dim_geolocation` | 19,015 | ZIP-prefix geography |
| `dim_products` | 32,951 | Product attributes |
| `dim_sellers` | 3,095 | Seller attributes |

### Facts

| Table | Rows | Grain |
|---|---:|---|
| `fact_orders` | 99,441 | Order |
| `fact_order_items` | 112,650 | Order item |
| `fact_payments` | 103,886 | Payment record |
| `fact_reviews` | 99,224 | Review record |

Keeping separate fact grains helps prevent incorrect aggregation when orders have multiple items, payments or reviews.

### Analytics views

| View | Business purpose |
|---|---|
| `analytics.vw_monthly_sales` | Sales trends |
| `analytics.vw_customer_metrics` | Customer behavior |
| `analytics.vw_product_performance` | Product performance |
| `analytics.vw_seller_performance` | Seller performance |
| `analytics.vw_delivery_performance` | Delivery efficiency |
| `analytics.vw_order_financials` | Order-level financial analysis |

## Data quality and financial reconciliation

Validation includes row counts, required identifiers, configured uniqueness, output schemas and financial consistency. SQL checks recorded 14 critical passes and three expected warnings. Spark recorded 20 successful validation checks.

Financial reconciliation independently compares order item prices and freight charges with recorded payments. SQL and Spark reconciliation totals matched.

| Reconciliation metric | Result |
|---|---:|
| Matched orders | 98,089 |
| Orders missing items | 775 |
| Mismatched orders | 576 |
| Orders missing payments | 1 |
| Item value | R$ 13,591,643.70 |
| Freight value | R$ 2,251,909.54 |
| Expected item + freight total | R$ 15,843,553.24 |
| Recorded payments | R$ 16,008,872.12 |
| Overall difference | R$ 165,318.88 |
| Comparable-order difference | R$ 2,870.39 |

Differences are retained for investigation rather than silently corrected. The overall difference is not equivalent to the comparable-order difference and should not be interpreted as confirmed financial loss.

## Airflow orchestration

The `olist_batch_pipeline` DAG coordinates the batch workflow:

```mermaid
flowchart LR
    A[validate_source_files] --> B[process_all_datasets]
    B --> C[validate_processed_datasets]
    C --> D[financial_reconciliation]
    D --> E[pipeline_complete]
```

A manual DAG run completed successfully. The current setup uses Airflow standalone with local SQLite metadata and a manually triggered workflow. It is not a production scheduler or a containerized Airflow deployment.

## Business intelligence

Apache Superset connects to PostgreSQL through a read-only database account and provides the **Olist - Executive Overview** dashboard.

The dashboard covers executive KPIs, sales trends, product performance, customer metrics and delivery performance. Observed delivery metrics include an average delivery duration of 12.56 days, an on-time rate of 91.89% and an average late delay of 9.56 days, according to the implemented dashboard metrics.

## Quick start: Dockerized Spark pipeline

### Prerequisites

- Git
- Docker Engine with Docker Compose (Docker Desktop with Linux containers on Windows)
- Original Olist CSV datasets
- Sufficient disk space for the Spark image and data

```bash
git clone https://github.com/ya78bansal/E_commerce_Data_pipeline.git
cd E_commerce_Data_pipeline
```

Place the CSV files in `data/raw/`, then run:

```bash
docker volume create ecommerce-spark-processed
docker compose -f docker-compose.spark.yml build
```

Process a small dataset first:

```bash
docker compose -f docker-compose.spark.yml run --rm spark-etl --dataset category_translation
```

Process all datasets:

```bash
docker compose -f docker-compose.spark.yml run --rm spark-etl
```

Run the same command again to verify reuse of existing validated output.

Inspect persistent output:

```bash
docker run --rm --mount type=volume,source=ecommerce-spark-processed,target=/data,readonly alpine:3.20 ls -lah /data
docker run --rm --mount type=volume,source=ecommerce-spark-processed,target=/data,readonly alpine:3.20 du -sh /data
```

The raw input is mounted read-only at `/app/data/raw`. Processed data is stored in the external named volume `ecommerce-spark-processed`, mounted at `/root/ecommerce-data/spark_processed`. Removing a job container does not remove this volume.

The initial image build took 126.6 seconds; an unchanged cached rebuild took 2.4 seconds on the development machine. These are observed local timings, not performance guarantees.

## Local Spark development (Linux / WSL2)

Install Python 3.12 and Java 17, then from the repository root:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements/spark.txt
python spark/run_pipeline.py --dataset all
```

Local output defaults to `~/ecommerce-data/spark_processed/`. On Windows, WSL2 native Linux storage is recommended for Parquet output to avoid filesystem permission issues encountered with Windows-mounted directories.

## PostgreSQL warehouse setup

Install PostgreSQL 17, create a database named `ecommerce_dw`, and configure the ingestion scripts using local environment variables. Inspect the database connection settings in `ingestion/test_db_connection.py` and the loaders before execution; do not commit real credentials.

Use the ingestion scripts to create and populate the nine source tables before running warehouse SQL. Verify the source tables and row counts using the included validation scripts.

Run the SQL files in order against the populated database:

```bash
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/01_create_dimensions.sql
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/02_load_dimensions.sql
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/03_create_load_facts.sql
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/04_financial_reconciliation.sql
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/05_investigate_financial_mismatches.sql
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/06_analytics_views.sql
psql -d ecommerce_dw -v ON_ERROR_STOP=1 -f sql/07_data_quality_tests.sql
```

**Warning:** Dimension and fact loading scripts are not currently idempotent. Do not rerun them against an already populated warehouse without reviewing their behavior. The Docker quick start runs Spark only; it does not provision PostgreSQL, Airflow or Superset.

## Automated testing and CI

Run tests locally in Linux or WSL2 with Python 3.12 and Java 17:

```bash
python -m pip install -r requirements/spark.txt -r requirements/dev.txt
python -m pytest tests/ -v
```

The five automated tests cover type conversion, valid input, duplicate keys, missing required identifiers and row-count mismatches.

GitHub Actions runs on pushes to `main`, pull requests targeting `main` and manual dispatch. It installs Python and Java, installs test dependencies, checks Python syntax and runs pytest. A deliberately failing assertion was used to verify that CI reports a failed check; the test branch was removed afterward.

CI does not currently deploy the application or execute the complete warehouse and Airflow integration. Branch protection is not established as part of this implementation.

## Security and operational considerations

- Credentials and local environment files are excluded from version control.
- Raw datasets are excluded from the Docker image and mounted read-only.
- Superset uses a read-only warehouse account.
- Docker output is persisted independently of job containers.
- The current Spark image runs as root and uses `local[2]`; production hardening and distributed execution are outside the current implementation.
- Local volumes are not a substitute for backups or distributed object storage.

## Roadmap

- [x] PostgreSQL data warehouse and dimensional modeling
- [x] PySpark batch ETL and Parquet processing
- [x] Apache Airflow orchestration
- [x] Apache Superset analytics
- [x] GitHub Actions continuous integration
- [x] Docker and Docker Compose
- [ ] S3-compatible object storage and data lake integration
- [ ] dbt transformations
- [ ] Apache Kafka event streaming
- [ ] Spark Structured Streaming
- [ ] Final end-to-end integration and documentation

Earlier MinIO and SeaweedFS configurations are experimental and are not part of the working Docker quick start. Continuous deployment is deferred until a deployment target is established.

## Author

**Yash Bansal** — Data engineering portfolio project.

[GitHub repository](https://github.com/ya78bansal/E_commerce_Data_pipeline)

## Data attribution

Dataset: Brazilian E-Commerce Public Dataset by Olist, available on Kaggle. Refer to the original dataset page for its licensing and usage terms. Raw datasets are not redistributed in this repository.
