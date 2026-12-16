import pandas as pd

orders = pd.read_csv("data/raw/olist_orders_dataset.csv")
customers = pd.read_csv("data/raw/olist_customers_dataset.csv")
order_items = pd.read_csv("data/raw/olist_order_items_dataset.csv")

products = pd.read_csv("data/raw/olist_products_dataset.csv")
sellers = pd.read_csv("data/raw/olist_sellers_dataset.csv")
payments = pd.read_csv("data/raw/olist_order_payments_dataset.csv")
reviews = pd.read_csv("data/raw/olist_order_reviews_dataset.csv")


print("Customer ID duplicates:", customers["customer_id"].duplicated().sum())

print("Order item duplicates:", order_items.duplicated().sum())

print(
    "Duplicate order-item keys:",
    order_items.duplicated(["order_id", "order_item_id"]).sum()
)


customer_ids = set(customers["customer_id"])

missing_customers = ~orders["customer_id"].isin(customer_ids)

print("Orders with missing customer:", missing_customers.sum())


product_ids = set(products["product_id"])

missing_products = ~order_items["product_id"].isin(product_ids)

print("Order items with missing products:", missing_products.sum())


seller_ids = set(sellers["seller_id"])

missing_sellers = ~order_items["seller_id"].isin(seller_ids)

print("Order items with missing sellers:", missing_sellers.sum())


missing_payment_orders = ~payments["order_id"].isin(set(orders["order_id"]))

print("Payments with missing orders:", missing_payment_orders.sum())


missing_review_orders = ~reviews["order_id"].isin(set(orders["order_id"]))

print("Reviews with missing orders:", missing_review_orders.sum())