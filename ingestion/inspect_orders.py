import pandas as pd

orders = pd.read_csv("data/raw/olist_orders_dataset.csv")

print(orders.shape)
print(orders.columns.tolist())
print(orders.head())
print(orders.info())

print("Duplicate order IDs:", orders["order_id"].duplicated().sum())
print(orders.isna().sum())
print(orders["order_status"].value_counts())