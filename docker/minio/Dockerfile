
FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fL \
    https://dl.min.io/server/minio/release/linux-amd64/minio \
    -o /usr/local/bin/minio \
    && chmod +x /usr/local/bin/minio

EXPOSE 9000 9001

VOLUME /data

ENTRYPOINT ["/usr/local/bin/minio"]
CMD ["server", "/data", "--console-address", ":9001"]
