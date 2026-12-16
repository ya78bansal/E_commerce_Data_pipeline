import os

import pandas as pd
import psycopg
from dotenv import load_dotenv


load_dotenv()


def convert_value(value):
    """
    Convert Pandas/NumPy values into normal Python values
    that Psycopg can safely send to PostgreSQL.
    """

    if pd.isna(value):
        return None

    if isinstance(value, pd.Timestamp):
        return value.to_pydatetime()

    if hasattr(value, "item"):
        return value.item()

    return value


tables = {
    "products": {
        "file": "data/raw/olist_products_dataset.csv",
        "columns": [
            "product_id",
            "product_category_name",
            "product_name_length",
            "product_description_length",
            "product_photos_qty",
            "product_weight_g",
            "product_length_cm",
            "product_height_cm",
            "product_width_cm",
        ],
        "rename": {
            "product_name_lenght": "product_name_length",
            "product_description_lenght": "product_description_length",
        },
    },

    "sellers": {
        "file": "data/raw/olist_sellers_dataset.csv",
        "columns": [
            "seller_id",
            "seller_zip_code_prefix",
            "seller_city",
            "seller_state",
        ],
    },

    "payments": {
        "file": "data/raw/olist_order_payments_dataset.csv",
        "columns": [
            "order_id",
            "payment_sequential",
            "payment_type",
            "payment_installments",
            "payment_value",
        ],
    },

    "reviews": {
        "file": "data/raw/olist_order_reviews_dataset.csv",
        "columns": [
            "review_id",
            "order_id",
            "review_score",
            "review_comment_title",
            "review_comment_message",
            "review_creation_date",
            "review_answer_timestamp",
        ],
    },

    "geolocation": {
        "file": "data/raw/olist_geolocation_dataset.csv",
        "columns": [
            "geolocation_zip_code_prefix",
            "geolocation_lat",
            "geolocation_lng",
            "geolocation_city",
            "geolocation_state",
        ],
    },

    "category_translation": {
        "file": "data/raw/product_category_name_translation.csv",
        "columns": [
            "product_category_name",
            "product_category_name_english",
        ],
    },
}


with psycopg.connect(
    host=os.getenv("DB_HOST"),
    port=os.getenv("DB_PORT"),
    dbname=os.getenv("DB_NAME"),
    user=os.getenv("DB_USER"),
    password=os.getenv("DB_PASSWORD"),
) as connection:

    with connection.cursor() as cursor:

        for table_name, config in tables.items():

            print(f"Loading {table_name}...")

            df = pd.read_csv(config["file"])

            # Convert date columns to datetime
            if "review_creation_date" in df.columns:
                df["review_creation_date"] = pd.to_datetime(
                    df["review_creation_date"]
                )

            if "review_answer_timestamp" in df.columns:
                df["review_answer_timestamp"] = pd.to_datetime(
                    df["review_answer_timestamp"]
                )

            # Rename source columns to warehouse column names
            if "rename" in config:
                df = df.rename(columns=config["rename"])

            columns = config["columns"]

            column_names = ", ".join(columns)

            placeholders = ", ".join(
                ["%s"] * len(columns)
            )

            query = f"""
                INSERT INTO {table_name} (
                    {column_names}
                )
                VALUES (
                    {placeholders}
                )
            """

            rows = (
                tuple(convert_value(value) for value in row)
                for row in df[columns].itertuples(
                    index=False,
                    name=None
                )
            )

            cursor.executemany(
                query,
                rows,
            )

            print(
                f"Loaded {len(df)} rows into {table_name}."
            )

    connection.commit()


print("All remaining tables loaded successfully.")