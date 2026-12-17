# Build and test environment. Rust never runs on the host.
FROM rust:1.100-bookworm

RUN rustup component add rustfmt

# Caches live in named volumes; world-writable so the container can run as the host user
ENV CARGO_HOME=/cargo CARGO_TARGET_DIR=/target
RUN mkdir -p /cargo /target && chmod 1777 /cargo /target
WORKDIR /app
