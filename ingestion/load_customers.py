import os

import pandas as pd
import psycopg
from dotenv import load_dotenv


load_dotenv()

customers = pd.read_csv("data/raw/olist_customers_dataset.csv")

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
            INSERT INTO customers (
                customer_id,
                customer_unique_id,
                customer_zip_code_prefix,
                customer_city,
                customer_state
            )
            VALUES (%s, %s, %s, %s, %s)
            """,
            customers.itertuples(index=False, name=None),
        )

    connection.commit()

print(f"Loaded {len(customers)} customers into PostgreSQL.")