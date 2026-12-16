
DATASETS = {
    "orders": {
        "file": "olist_orders_dataset.csv",
        "expected_rows": 99441,
        "unique_keys": ["order_id"],
        "required_columns": ["order_id", "customer_id"],
        "types": {
            "order_purchase_timestamp": "timestamp",
            "order_approved_at": "timestamp",
            "order_delivered_carrier_date": "timestamp",
            "order_delivered_customer_date": "timestamp",
            "order_estimated_delivery_date": "timestamp",
        },
    },

    "customers": {
        "file": "olist_customers_dataset.csv",
        "expected_rows": 99441,
        "unique_keys": ["customer_id"],
        "required_columns": [
            "customer_id",
            "customer_unique_id",
        ],
        "types": {},
    },

    "order_items": {
        "file": "olist_order_items_dataset.csv",
        "expected_rows": 112650,
        "unique_keys": ["order_id", "order_item_id"],
        "required_columns": [
            "order_id",
            "order_item_id",
            "product_id",
            "seller_id",
        ],
        "types": {
            "order_item_id": "integer",
            "shipping_limit_date": "timestamp",
            "price": "decimal(12,2)",
            "freight_value": "decimal(12,2)",
        },
    },

    "payments": {
        "file": "olist_order_payments_dataset.csv",
        "expected_rows": 103886,
        "unique_keys": [
            "order_id",
            "payment_sequential",
        ],
        "required_columns": [
            "order_id",
            "payment_sequential",
        ],
        "types": {
            "payment_sequential": "integer",
            "payment_installments": "integer",
            "payment_value": "decimal(12,2)",
        },
    },

    "reviews": {
        "file": "olist_order_reviews_dataset.csv",
        "expected_rows": 99224,
        "unique_keys": [],
        "required_columns": [
            "review_id",
            "order_id",
        ],
        "types": {
            "review_score": "integer",
            "review_creation_date": "timestamp",
            "review_answer_timestamp": "timestamp",
        },
    },

    "products": {
        "file": "olist_products_dataset.csv",
        "expected_rows": 32951,
        "unique_keys": ["product_id"],
        "required_columns": ["product_id"],
        "types": {
            "product_name_lenght": "integer",
            "product_description_lenght": "integer",
            "product_photos_qty": "integer",
            "product_weight_g": "double",
            "product_length_cm": "double",
            "product_height_cm": "double",
            "product_width_cm": "double",
        },
    },

    "sellers": {
        "file": "olist_sellers_dataset.csv",
        "expected_rows": 3095,
        "unique_keys": ["seller_id"],
        "required_columns": ["seller_id"],
        "types": {},
    },

    "geolocation": {
        "file": "olist_geolocation_dataset.csv",
        "expected_rows": 1000163,
        "unique_keys": [],
        "required_columns": [
            "geolocation_zip_code_prefix",
        ],
        "types": {
            "geolocation_lat": "double",
            "geolocation_lng": "double",
        },
    },

    "category_translation": {
        "file": "product_category_name_translation.csv",
        "expected_rows": 71,
        "unique_keys": ["product_category_name"],
        "required_columns": [
            "product_category_name",
            "product_category_name_english",
        ],
        "types": {},
    },
}
