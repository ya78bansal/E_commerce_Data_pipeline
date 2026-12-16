import os

import psycopg
from dotenv import load_dotenv


load_dotenv()


with psycopg.connect(
    host=os.getenv("DB_HOST"),
    port=os.getenv("DB_PORT"),
    dbname=os.getenv("DB_NAME"),
    user=os.getenv("DB_USER"),
    password=os.getenv("DB_PASSWORD"),
) as connection:

    with connection.cursor() as cursor:

        print("\n=== ROW COUNTS ===")

        tables = [
            "orders",
            "customers",
            "order_items",
            "products",
            "sellers",
            "payments",
            "reviews",
            "geolocation",
            "category_translation",
        ]

        for table in tables:

            cursor.execute(
                f"SELECT COUNT(*) FROM {table}"
            )

            count = cursor.fetchone()[0]

            print(f"{table}: {count}")


        print("\n=== RELATIONSHIP CHECKS ===")

        cursor.execute("""
            SELECT COUNT(*)
            FROM order_items oi
            LEFT JOIN orders o
                ON oi.order_id = o.order_id
            WHERE o.order_id IS NULL
        """)

        print(
            "Order items without orders:",
            cursor.fetchone()[0]
        )


        cursor.execute("""
            SELECT COUNT(*)
            FROM order_items oi
            LEFT JOIN products p
                ON oi.product_id = p.product_id
            WHERE p.product_id IS NULL
        """)

        print(
            "Order items without products:",
            cursor.fetchone()[0]
        )


        cursor.execute("""
            SELECT COUNT(*)
            FROM order_items oi
            LEFT JOIN sellers s
                ON oi.seller_id = s.seller_id
            WHERE s.seller_id IS NULL
        """)

        print(
            "Order items without sellers:",
            cursor.fetchone()[0]
        )


        cursor.execute("""
            SELECT COUNT(*)
            FROM payments p
            LEFT JOIN orders o
                ON p.order_id = o.order_id
            WHERE o.order_id IS NULL
        """)

        print(
            "Payments without orders:",
            cursor.fetchone()[0]
        )


        cursor.execute("""
            SELECT COUNT(*)
            FROM reviews r
            LEFT JOIN orders o
                ON r.order_id = o.order_id
            WHERE o.order_id IS NULL
        """)

        print(
            "Reviews without orders:",
            cursor.fetchone()[0]
        )


print("\nDatabase validation completed.")