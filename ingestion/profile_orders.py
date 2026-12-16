import pandas as pd

orders = pd.read_parquet("data/processed/orders.parquet")

print("Rows:", len(orders))
print("Columns:", len(orders.columns))

print("\nNull values:")
print(orders.isna().sum())

print("\nOrder status:")
print(orders["order_status"].value_counts())

print("\nData types:")
print(orders.dtypes)