
FROM python:3.12-slim-bookworm

# Configure environment variables
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 \
    SPARK_LOCAL_IP=127.0.0.1 \
    HOME=/root

# Install Java 17
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        openjdk-17-jre-headless \
        procps && \
    rm -rf /var/lib/apt/lists/*

# Set application working directory
WORKDIR /app

# Copy dependency requirements
COPY requirements/spark.txt /app/requirements/spark.txt

# Install PySpark
RUN python -m pip install --no-cache-dir \
    -r requirements/spark.txt

# Copy existing Spark application
COPY spark/ /app/spark/

# Create input and output directories
RUN mkdir -p /app/data/raw \
    /root/ecommerce-data/spark_processed

# Configure pipeline entry point
ENTRYPOINT ["python", "spark/run_pipeline.py"]

# Default dataset
CMD ["--dataset", "all"]
