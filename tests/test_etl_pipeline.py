
from copy import deepcopy
from decimal import Decimal

import pytest

from dataset_config import DATASETS
from etl_pipeline import transform_dataset, validate_dataset


@pytest.fixture
def payment_config():
    config = deepcopy(DATASETS["payments"])
    config["expected_rows"] = 3
    return config


@pytest.fixture
def payment_df(spark):
    return spark.createDataFrame(
        [
            ("ORD101", "1", "2", "150.50"),
            ("ORD102", "1", "1", "250.75"),
            ("ORD103", "1", "3", "300.00"),
        ],
        [
            "order_id",
            "payment_sequential",
            "payment_installments",
            "payment_value",
        ],
    )


# Test 1: Verify data type transformation
def test_transform_dataset(payment_df, payment_config):
    result = transform_dataset(
        payment_df,
        payment_config,
    )

    types = dict(result.dtypes)

    assert types["payment_sequential"] == "int"
    assert types["payment_installments"] == "int"
    assert types["payment_value"] == "decimal(12,2)"
    assert types["processed_at"] == "timestamp"

    row = result.filter("order_id = 'ORD101'").first()

    assert row.payment_value == Decimal("150.50")
    assert row.payment_installments == 2
    assert row.processed_at is not None


# Test 2: Accept valid records
def test_validate_valid_dataset(payment_df, payment_config):
    result = transform_dataset(
        payment_df,
        payment_config,
    )

    total_rows = validate_dataset(
        result,
        payment_config,
    )

    assert total_rows == 999


# Test 3: Reject duplicate composite keys
def test_duplicate_keys(payment_df, payment_config):
    duplicate_df = payment_df.union(
        payment_df.filter("order_id = 'ORD101'")
    )

    payment_config["expected_rows"] = 4

    with pytest.raises(
        ValueError,
        match="Duplicate keys found",
    ):
        validate_dataset(duplicate_df, payment_config)


# Test 4: Reject missing required values
def test_missing_required_values(spark, payment_config):
    invalid_df = spark.createDataFrame(
        [
            ("ORD101", "1", "2", "150.50"),
            (None, "1", "1", "250.75"),
            ("ORD103", "1", "3", "300.00"),
        ],
        [
            "order_id",
            "payment_sequential",
            "payment_installments",
            "payment_value",
        ],
    )

    with pytest.raises(
        ValueError,
        match="Invalid values found in order_id",
    ):
        validate_dataset(invalid_df, payment_config)


# Test 5: Reject incorrect row counts
def test_row_count_mismatch(payment_df, payment_config):
    payment_config["expected_rows"] = 5

    with pytest.raises(
        ValueError,
        match="Row count mismatch",
    ):
        validate_dataset(payment_df, payment_config)
