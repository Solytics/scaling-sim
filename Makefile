# All Rust runs in Docker (compose service `rust`); R/Quarto run on the host.
RUN := docker compose run --rm rust

.PHONY: image test

image:
	docker compose --profile dev build

test:
	$(RUN) cargo test --release
