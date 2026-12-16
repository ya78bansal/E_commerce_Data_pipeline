import pandas as pd

files = [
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

for file in files:
    df = pd.read_csv(f"data/raw/{file}")

    print("\n" + "=" * 60)
    print(file)
    print("Shape:", df.shape)
    print("Columns:", df.columns.tolist())