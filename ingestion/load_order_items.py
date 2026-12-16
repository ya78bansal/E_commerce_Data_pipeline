import os

import pandas as pd
import psycopg
from dotenv import load_dotenv


load_dotenv()

order_items = pd.read_csv("data/raw/olist_order_items_dataset.csv")

order_items["shipping_limit_date"] = pd.to_datetime(
    order_items["shipping_limit_date"]
)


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
            INSERT INTO order_items (
                order_id,
                order_item_id,
                product_id,
                seller_id,
                shipping_limit_date,
                price,
                freight_value
            )
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            """,
            order_items.itertuples(index=False, name=None),
        )

    connection.commit()

print(f"Loaded {len(order_items)} order items into PostgreSQL.")