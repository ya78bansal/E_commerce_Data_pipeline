import pandas as pd

orders = pd.read_csv("data/raw/olist_orders_dataset.csv")

timestamp_columns = [
    "order_purchase_timestamp",
    "order_approved_at",
    "order_delivered_carrier_date",
    "order_delivered_customer_date",
    "order_estimated_delivery_date",
]

for column in timestamp_columns:
    orders[column] = pd.to_datetime(orders[column])

orders["delivery_days"] = (
    orders["order_delivered_customer_date"]
    - orders["order_purchase_timestamp"]
).dt.total_seconds() / 86400

orders["delivery_delay_days"] = (
    orders["order_delivered_customer_date"]
    - orders["order_estimated_delivery_date"]
).dt.total_seconds() / 86400

orders["late_delivery"] = orders["delivery_delay_days"].gt(0).where(
    orders["delivery_delay_days"].notna()
)



print(orders[["order_status", "delivery_days"]].head(10))

print("Average delivery days:", orders["delivery_days"].mean())

print("Late delivered orders:", orders["late_delivery"].sum())

delivered_orders = orders["order_delivered_customer_date"].notna()

late_delivered_orders = (
    delivered_orders & orders["late_delivery"]
)

late_rate = (
    late_delivered_orders.sum()
    / delivered_orders.sum()
    * 100
)

print(orders["late_delivery"].value_counts(dropna=False))

print("Late delivery rate:", late_rate)
orders.to_parquet("data/processed/orders.parquet", index=False)