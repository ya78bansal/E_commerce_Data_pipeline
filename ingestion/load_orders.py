import os

import pandas as pd
import psycopg
from dotenv import load_dotenv


load_dotenv()

def convert_value(value):
    if pd.isna(value):
        return None

    if isinstance(value, pd.Timestamp):
        return value.to_pydatetime()

    return value

orders = pd.read_parquet("data/processed/orders.parquet")

with psycopg.connect(
    host=os.getenv("DB_HOST"),
    port=os.getenv("DB_PORT"),
    dbname=os.getenv("DB_NAME"),
    user=os.getenv("DB_USER"),
    password=os.getenv("DB_PASSWORD"),
) as connection:

    with connection.cursor() as cursor:

        cursor.executemany(
            """
            INSERT INTO orders (
                order_id,
                customer_id,
                order_status,
                order_purchase_timestamp,
                order_approved_at,
                order_delivered_carrier_date,
                order_delivered_customer_date,
                order_estimated_delivery_date,
                delivery_days,
                delivery_delay_days,
                late_delivery
            )
            VALUES (
                %s, %s, %s, %s, %s, %s,
                %s, %s, %s, %s, %s
            )
            """,
             (
        tuple(convert_value(value) for value in row)
        for row in orders.itertuples(index=False, name=None)
    ),
        )

    connection.commit()

print(f"Loaded {len(orders)} orders into PostgreSQL.")