import pandas as pd

orders = pd.read_parquet("data/processed/orders.parquet")

print(orders.shape)
print(orders.dtypes)