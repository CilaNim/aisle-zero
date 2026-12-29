FROM rust:1.85-slim-bookworm AS builder
WORKDIR /app
COPY Cargo.toml ./
COPY src ./src
RUN cargo build --release --locked 2>/dev/null || cargo build --release

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=builder /app/target/release/aisle-zero-relay /usr/local/bin/aisle-zero-relay
ENV PORT=8080
EXPOSE 8080
CMD ["/usr/local/bin/aisle-zero-relay"]
