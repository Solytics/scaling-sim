# All Rust runs in Docker (compose service `rust`); R/Quarto run on the host.
RUN := docker compose run --rm rust

.PHONY: image test sim

image:
	docker compose --profile dev build

test:
	$(RUN) cargo test --release

# Headless runs; findings come from these CSVs, analysed in R.
sim:
	$(RUN) sh -c 'cargo build -q --release \
	  && B=/target/release/scaling_sim \
	  && $$B growth --a 1 --b 0.75 --c 0.1 --m0 1 --dt 1e-3 --t-max 400 --every 100 --out data/growth/b0.75.csv \
	  && $$B growth --a 1 --b 1 --c 0.5 --m0 1 --dt 1e-3 --t-max 20 --every 100 --out data/growth/b1.csv \
	  && $$B growth --a 1 --b 1.25 --c 0 --m0 1 --dt 1e-3 --t-max 10 --m-cap 1e12 --every 100 --out data/growth/b1.25.csv \
	  && $$B cycles --a 1 --b 1.25 --m0 1 --factor 10 --count 8 --out data/growth/cycles.csv \
	  && for p in 0 4 8; do $$B wbe --branching 2 --poiseuille $$p --max-levels 60 --out data/organisms/wbe_n2_p$$p.csv; done \
	  && $$B wbe --branching 3 --poiseuille 0 --max-levels 60 --out data/organisms/wbe_n3_p0.csv'
