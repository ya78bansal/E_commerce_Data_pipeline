
import os

import boto3
from botocore.config import Config
from dotenv import load_dotenv

load_dotenv()

access_key = os.getenv("MINIO_ROOT_USER")
secret_key = os.getenv("MINIO_ROOT_PASSWORD")

if not access_key or not secret_key:
    raise RuntimeError("Missing storage credentials in .env")

s3 = boto3.client(
    "s3",
    endpoint_url="http://127.0.0.1:8333",
    aws_access_key_id=access_key,
    aws_secret_access_key=secret_key,
    region_name="us-east-1",
    config=Config(s3={"addressing_style": "path"}),
)

buckets = [
    "ecommerce-raw",
    "ecommerce-processed",
    "ecommerce-curated",
]

existing_buckets = {
    bucket["Name"]
    for bucket in s3.list_buckets().get("Buckets", [])
}

for bucket_name in buckets:
    if bucket_name in existing_buckets:
        print(f"Already exists: {bucket_name}")
    else:
        s3.create_bucket(Bucket=bucket_name)
        print(f"Created: {bucket_name}")

print("\nAvailable buckets:")
for bucket in s3.list_buckets().get("Buckets", []):
    print(f" - {bucket['Name']}")
