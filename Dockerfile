# Build and test environment. Rust never runs on the host.
FROM rust:1.100-bookworm

# Web app: wasm32 target + bindgen CLI; version must match the wasm-bindgen pin in webcore/Cargo.toml
ARG WASM_BINDGEN=0.2.130
RUN rustup target add wasm32-unknown-unknown && rustup component add rustfmt \
    && cargo install --locked wasm-bindgen-cli --version ${WASM_BINDGEN}

# wasm-opt shrinks the web app; Debian's binaryen 108 breaks Rust 1.100 output
ARG BINARYEN=version_133
RUN curl -fsSL https://github.com/WebAssembly/binaryen/releases/download/${BINARYEN}/binaryen-${BINARYEN}-x86_64-linux.tar.gz \
    | tar -xz -C /opt \
    && ln -s /opt/binaryen-${BINARYEN}/bin/wasm-opt /usr/local/bin/wasm-opt

# Caches live in named volumes; world-writable so the container can run as the host user
ENV CARGO_HOME=/cargo CARGO_TARGET_DIR=/target
RUN mkdir -p /cargo /target && chmod 1777 /cargo /target
WORKDIR /app
