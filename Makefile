# All Rust runs in Docker (compose service `rust`); R/Quarto run on the host.
SHELL := /bin/bash
RUN := docker compose run --rm rust

.PHONY: image test sim data report wasm web publish up url down

image:
	docker compose --profile dev build

test:
	$(RUN) sh -c 'cargo test --release && cd webcore && cargo test --release'

# Headless runs; findings come from these CSVs, analysed in R. Old CSVs go first: R globs both dirs.
sim:
	rm -rf data/growth data/organisms data/cities data/firms
	$(RUN) sh -c 'cargo build -q --release \
	  && B=/target/release/scaling_sim \
	  && $$B growth --a 1 --b 0.75 --c 0.1 --m0 1 --dt 1e-3 --t-max 400 --every 100 --out data/growth/b0.75.csv \
	  && $$B growth --a 1 --b 1 --c 0.5 --m0 1 --dt 1e-3 --t-max 20 --every 100 --out data/growth/b1.csv \
	  && $$B growth --a 1 --b 1.25 --c 0 --m0 1 --dt 1e-3 --t-max 10 --m-cap 1e12 --every 100 --out data/growth/b1.25.csv \
	  && $$B cycles --a 1 --b 1.25 --m0 1 --factor 10 --count 8 --out data/growth/cycles.csv \
	  && for p in 0 4 8; do $$B wbe --branching 2 --poiseuille $$p --max-levels 60 --out data/organisms/wbe_n2_p$$p.csv || exit 1; done \
	  && $$B wbe --branching 3 --poiseuille 0 --max-levels 60 --out data/organisms/wbe_n3_p0.csv \
	  && $$B city --alpha 0.6667 --n-min 100 --n-max 10000 --cities 30 --seed 1 --out data/cities/alpha0.667.csv \
	  && $$B city --alpha 1 --n-min 100 --n-max 10000 --cities 30 --seed 1 --out data/cities/alpha1.csv \
	  && $$B firms --a 0.1 --b 0.75 --c 0.1 --sigma 0.12 --n 20000 --seed 1 --out data/firms/b0.75_s0.12.csv \
	  && $$B firms --a 0.1 --b 0.75 --c 0.1 --sigma 0.16 --n 20000 --seed 1 --out data/firms/b0.75_s0.16.csv \
	  && $$B firms --a 0.15 --b 1 --c 0.1 --sigma 0.25 --n 20000 --seed 1 --out data/firms/b1_s0.25.csv'

# Downloads every row of analysis/sources.tsv to data/raw/ (host: curl, sha256sum) and checks its hash.
# On a mismatch, inspect the new file, then update sha256 and downloaded together.
# AnAge serves only its latest release. A CRAN 404 means the tarball moved to .../src/contrib/Archive/asbio/.
# DBnomics files change when DBnomics re-indexes. Then inspect the file and update sha256 and downloaded together.
# Dryad rows need an API token; it is fetched only when the TSV has a datadryad.org URL.
# SEC rows (about 5.5 GB in total) need a contact in ~/.secrets/sec.env (SEC_USER_AGENT); SEC blocks anonymous clients.
# A file whose hash matches is not downloaded again, so the large files stay on disk to make reruns cheap.
data:
	@set -eo pipefail; mkdir -p data/raw; \
	if grep -q datadryad.org analysis/sources.tsv; then \
	  [ -f ~/.secrets/dryad.env ] || { echo "Dryad API account missing: see CLAUDE.md"; exit 1; }; \
	  . ~/.secrets/dryad.env; \
	  token=$$(printf 'grant_type=client_credentials&client_id=%s&client_secret=%s' \
	    "$$DRYAD_CLIENT_ID" "$$DRYAD_CLIENT_SECRET" \
	    | curl -fsS --data @- https://datadryad.org/oauth/token \
	    | sed -n 's/.*"access_token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p') || token=; \
	  [ -n "$$token" ] || { echo "Dryad token request failed"; exit 1; }; \
	fi; \
	if grep -q sec.gov analysis/sources.tsv; then \
	  [ -f ~/.secrets/sec.env ] || { echo "SEC contact missing: see CLAUDE.md"; exit 1; }; \
	  . ~/.secrets/sec.env; \
	  [ -n "$$SEC_USER_AGENT" ] || { echo "SEC contact missing: see CLAUDE.md"; exit 1; }; \
	fi; \
	tail -n +2 analysis/sources.tsv | while IFS=$$'\t' read -r id file url lic bib date sha; do \
	  if [ -f data/raw/$$file ] && echo "$$sha  data/raw/$$file" | sha256sum -c --status -; then \
	    echo "data/raw/$$file: OK (cached)"; continue; fi; \
	  case $$url in \
	    *datadryad.org*) h="Authorization: Bearer $$token";; \
	    *sec.gov*) h="User-Agent: $$SEC_USER_AGENT";; \
	    *) h="X-None: 1";; esac; \
	  printf '%s\n' "$$h" | curl -fsSL -H @- -o data/raw/$$file "$$url"; \
	  echo "$$sha  data/raw/$$file" | sha256sum -c -; \
	  case $$url in *sec.gov*) sleep 0.2;; esac; \
	done

# Reports in German (analysis/*.qmd) and English (analysis/en/*.qmd); code in analysis/R/
REPORTS := growth organisms cities companies

report:
	for r in $(REPORTS); do \
	  quarto render analysis/$$r.qmd && quarto render analysis/en/$$r.qmd || exit 1; done
	mkdir -p web/reports/en && for r in $(REPORTS); do cp analysis/$$r.html web/reports/ && cp analysis/en/$$r.html web/reports/en/ || exit 1; done

# Web app stage 1: Rust core as wasm (webcore/) into ui/src/wasm/.
wasm:
	$(RUN) sh -c 'cd webcore && cargo build --release --target wasm32-unknown-unknown \
	  && wasm-bindgen --target web --no-typescript --out-dir ../ui/src/wasm /target/wasm32-unknown-unknown/release/webcore.wasm \
	  && wasm-opt -Oz --strip-debug --strip-producers -o ../ui/src/wasm/webcore_bg.wasm ../ui/src/wasm/webcore_bg.wasm'

# Web app stage 2 (host: npm): tests, build, one prerendered page per URL, MathJax for the reports, site check.
web: wasm
	cd ui && npm ci && npm test && rm -rf ../web/assets ../web/mathjax && npm run build && node scripts/prerender.mjs \
	  && cp -r node_modules/mathjax/es5 ../web/mathjax && node scripts/check-site.mjs

# Clean main at origin/main only; builds reports and app from an empty web/, then replaces the site
# repo's content with web/. Commits as Jens (GitHub noreply address), never the machine identity.
SITE_REPO ?= git@github.com:solytics/scaling-sim-site.git
SITE_AUTHOR := -c user.name="Jens Laufer" -c user.email="2699798+jenslaufer@users.noreply.github.com"
publish:
	@test "$$(git rev-parse --abbrev-ref HEAD)" = main || { echo "publish: not on main" >&2; exit 1; }
	@test -z "$$(git status --porcelain)" || { echo "publish: working tree not clean" >&2; exit 1; }
	git fetch -q origin main
	@test "$$(git rev-parse HEAD)" = "$$(git rev-parse origin/main)" || { echo "publish: HEAD is not origin/main" >&2; exit 1; }
	find web -mindepth 1 ! -name .gitkeep -delete
	$(MAKE) report web
	cd ui && node scripts/check-site.mjs --strict
	set -e; tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT; \
	  git clone --depth 1 $(SITE_REPO) "$$tmp"; \
	  rsync -a --delete --exclude .git --exclude .gitkeep web/ "$$tmp"/; \
	  git -C "$$tmp" add -A; \
	  if git -C "$$tmp" diff --cached --quiet; then echo "publish: nothing changed"; exit 0; fi; \
	  git -C "$$tmp" $(SITE_AUTHOR) commit -q -m "Publish $$(git rev-parse --short HEAD)"; \
	  git -C "$$tmp" push origin HEAD:main

up:
	@test "$$(git rev-parse --show-toplevel)" = "$$HOME/repos/scaling-sim" || { echo "up: run from ~/repos/scaling-sim" >&2; exit 1; }
	docker compose up -d

url:
	@docker compose logs tunnel | grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' | tail -1

down:
	docker compose down
