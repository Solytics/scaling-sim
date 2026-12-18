# scaling-sim

Simulations of Geoffrey West's scaling theory (*Scale*, 2017, with Bettencourt, Brown and Enquist),
each checked against open data. Volume 2 of a complexity-science series; volume 1 is
network-success-sim (Barabási's networks, https://network.solytics.de).
West explains scaling through networks: blood vessels, roads, supply lines. That links the two volumes.

Design: [docs/superpowers/specs/2026-12-17-scaling-design.md](docs/superpowers/specs/2026-12-17-scaling-design.md).
Plan 1: [docs/superpowers/plans/2026-12-17-organisms-and-growth.md](docs/superpowers/plans/2026-12-17-organisms-and-growth.md).
Plan 2: [docs/superpowers/plans/2026-12-17-cities.md](docs/superpowers/plans/2026-12-17-cities.md).
Plan 3: [docs/superpowers/plans/2026-12-18-companies.md](docs/superpowers/plans/2026-12-18-companies.md).

## Status

| Plan | Content | State |
|---|---|---|
| 1 | Organisms and the growth equation: simulation, data, two reports | built |
| 2 | Cities: interaction model, OECD, German and US data, one report | built |
| 3 | Companies: firm mortality model, SEC filings, one report | built |
| 4 | Web app: static site (wasm core, prerendered pages, GitHub Pages), as in volume 1 | built; not yet published |

The web app is built but not yet published: the GitHub repos and the DNS record are missing (see Web app). Findings live in the reports.
Reports opened outside the site show TeX source: they load MathJax from the site's `/mathjax`.

## Research questions

1. **Organisms (plan 1)** – does a space-filling fractal supply network give metabolic rate B ∝ M^¾ (Kleiber; West, Brown and Enquist 1997)? What exponent do mammals and other animals show in open data, with its 95 % CI next to ⅔ and ¾? ¾ is never presented as settled.
2. **Growth equation (plan 1)** – dm/dt = a·m^b − c·m. With b < 1 growth stops at a plateau. With b = 1 growth is exponential or decays. With b > 1 it ends in a finite-time singularity, and a reset just before each blow-up gives ever faster innovation cycles.
3. **Cities (plan 2)** – does an interaction model of agents meeting in space give β ≈ 1.15 for socio-economic outputs and ≈ 0.85 for infrastructure (Bettencourt 2013)? How much does the delineation of cities change the exponent (Leitão et al. 2016; Arcaute et al. 2015)?
4. **Companies (plan 3)** – do companies scale sublinearly, and is their death risk independent of age (Daepp et al. 2015)? The data is right-censored; the report says so and uses survival methods.

Each finding carries its source and the criticism of it.

## Architecture

- **Model** (`src/`): pure Rust. `wbe` builds the West–Brown–Enquist tree from aorta to capillaries. `growth` integrates the growth equation and the cycles. `city` settles agents in space, builds the road network and counts interactions. `firm` lets firms grow noisily to a plateau and die below a floor. `rng` is a small seeded SplitMix64.
- **Measuring**: headless runs (`make sim`) write CSV to `data/`. R/Quarto reports in `analysis/` do the fitting, in German (`analysis/*.qmd`) and English (`analysis/en/*.qmd`). Both run the same code from `analysis/R/`.
- **Data**: `make data` downloads open datasets to `data/raw/` and checks every SHA-256 (`analysis/sources.tsv`).
- **Toolchain**: Rust only in Docker (`Dockerfile`, `compose.yaml`, subnet 10.89.49.0/24). R and Quarto on the host.

| Path | Content |
|---|---|
| `src/wbe.rs` | WBE supply network: branching, Poiseuille correction, levels from aorta to capillaries |
| `src/growth.rs` | growth equation dm/dt = a·m^b − c·m, and innovation cycles for b > 1 |
| `src/city.rs` | interaction model: `settle` agents, `spanning_tree` of roads, `interactions`, `simulate` per city size |
| `src/firm.rs` | firm model: noisy growth to a plateau, death below a floor; many firms per run |
| `src/rng.rs` | SplitMix64 generator; same seed, same run |
| `src/export.rs` | CSV writers |
| `src/main.rs` | CLI: `growth`, `cycles`, `wbe`, `city`, `firms` |
| `tests/` | model, CLI, export, report and source tests (`reports.rs` checks anchors and chunks, `sources.rs` checks the TSV and that every reference has a DOI or URL) |
| `analysis/organisms.qmd`, `analysis/en/organisms.qmd` | organisms report: WBE model against three datasets |
| `analysis/growth.qmd`, `analysis/en/growth.qmd` | growth report: plateau, singularity, cycles |
| `analysis/cities.qmd`, `analysis/en/cities.qmd` | cities report: interaction model against OECD, German and US data; code in `analysis/R/cities.R` |
| `analysis/companies.qmd`, `analysis/en/companies.qmd` | companies report: simulated firm mortality against SEC filings (survival methods); code in `analysis/R/companies.R`; reduced SEC data cached in `data/derived/sec.rds` |
| `analysis/R/` | report code, one `## ---- label` section per chunk; `common.R` holds the language helpers |
| `analysis/references.bib` | bibliography: papers verified at doi.org (Crossref or DataCite); datasets without a DOI as `@misc` with `url` and `urldate` |
| `analysis/sources.tsv` | datasets: id, file, url, licence, bib key, download date, sha256 |
| `analysis/partials/` | MathJax and legal footer for the reports |
| `docs/superpowers/` | design and plans |

## Usage

```sh
make image    # build the Rust image once (Docker)
make test     # Rust tests (Docker)
make sim      # growth runs for b = 0.75, 1, 1.25, cycles, WBE for n = 2 (p = 0, 4, 8) and n = 3, city runs for α = 0.667 and α = 1 (30 cities, n = 100 to 10000, seed 1), firm runs for b = 0.75 (σ = 0.12, 0.16) and b = 1 (σ = 0.25; 20000 firms, seed 1) → data/growth/, data/organisms/, data/cities/, data/firms/ (Docker)
make data     # download analysis/sources.tsv to data/raw/ and check each sha256; skips files whose hash already matches (host: curl, sha256sum)
make report   # German and English reports → analysis/*.html, analysis/en/*.html, copied to web/reports/ and web/reports/en/ (host: R, Quarto)
make wasm     # Rust core as wasm → ui/src/wasm/ (Docker)
make web      # wasm, then ui/ tests, Vite build into web/, one prerendered page per URL, MathJax, site check (host: npm)
make up       # nginx on 127.0.0.1:8789 plus a Cloudflare quick tunnel; only from ~/repos/scaling-sim
make url      # print the tunnel URL
make down     # stop both
make publish  # needs Jens's go, see Web app
```

CLI: `docker compose run --rm rust cargo run --release -- growth|cycles|wbe|city|firms --help`.

`make data` fails on any hash mismatch. `analysis/R/growth.R` repeats the `make sim` parameters a, c and m0 for the growth runs; change both together. `analysis/R/companies.R` does the same for the firm parameters; it checks only b and σ against the CSVs, because a and c are not in the CSVs and are not checked.

The SEC rows need a contact in `~/.secrets/sec.env` as `SEC_USER_AGENT`: sec.gov answers 403 to anonymous clients. Without it `make data` stops with "SEC contact missing: see CLAUDE.md".

## Web app

A static site for https://scaling.solytics.de, built like volume 1. Nothing runs on a server.

- **Core**: `webcore/` compiles the Rust model to wasm (`make wasm`; wasm-bindgen-cli and binaryen are pinned in the `Dockerfile`). The browser runs the same model as the headless runs.
- **UI**: `ui/` (Vue 3, Vite, Tailwind, Observable Plot, KaTeX), in German and English. Text lives in `content/{story,laws,explore,ui}.{de,en}.toml`. It repeats report numbers by hand: update it after a report changes.
- **Pages**: `ui/scripts/prerender.mjs` writes one `index.html` per URL (status 200, content in the HTML) plus `sitemap.xml`. `404.html`, `CNAME`, `robots.txt` and `og.png` come from `ui/public/`. `og.png` is built from `og.svg` with `convert -density 96 -background none og.svg -depth 8 og.png`.
- **Reports**: `make report` copies the rendered HTML to `web/reports/` (German) and `web/reports/en/`. The reports load MathJax from `/mathjax`, which `make web` copies from npm. The law pages link to anchors in them (`organisms.html#kleiber`, `growth.html#plateau`, `cities.html#findings`, `companies.html#mortality`).
- **Check**: `ui/scripts/check-site.mjs` runs at the end of `make web`. It fails on third-party URLs, missing imprint or privacy links, pages without title, canonical, hreflang or sitemap entry, and missing static files. With `--strict` (used by `make publish`) it also fails on any sitemap URL missing from `web/`, so the reports must be built.
- **Preview**: `make up` serves `web/` through nginx on 127.0.0.1:8789 and a Cloudflare quick tunnel; `make url` prints the address. The host is headless, so look at the tunnel URL, never at localhost.
- **Publish**: `make publish` runs only on a clean `main` equal to `origin/main`. It empties `web/`, runs `make report web`, runs the strict check, copies `web/` to the site repo (`SITE_REPO`, default `git@github.com:solytics/scaling-sim-site.git`) and pushes as Jens's GitHub noreply identity. Only `web/` becomes public.

Three outside steps are still open. Each needs Jens's go:

1. Create the GitHub repo for `scaling-sim` and push `main`.
2. Create `solytics/scaling-sim-site` with GitHub Pages on `main` and the custom domain `scaling.solytics.de`, then add the DNS CNAME `scaling` → `solytics.github.io`.
3. Run `make publish`. Afterwards add a header link to volume 2 in network-success-sim (a separate change there).

## Data sources

Full list with URLs, licences, download dates and hashes: `analysis/sources.tsv`.

| Id | Content | Licence |
|---|---|---|
| `animaltraits` | AnimalTraits: mass and metabolic rate across animals (Herberstein et al. 2022, Zenodo) | CC0-1.0 |
| `anage` | AnAge: longevity, mass and metabolic rate (de Magalhães and Costa 2009) | CC-BY-3.0 |
| `savage` | `savage` dataset of the R package `asbio`, after Savage et al. 2004 | GPL-2.0-or-later |
| `oecd_gdp` | OECD functional urban areas (FUA): GDP, USD PPP | CC-BY-4.0 |
| `oecd_gdppc` | OECD FUA: GDP per head, USD PPP (gives population) | CC-BY-4.0 |
| `oecd_patents` | OECD FUA: patent applications | CC-BY-4.0 |
| `oecd_area1`, `oecd_area2` | OECD FUA: built-up area in km². Two files, because a DBnomics page holds at most 1000 series | CC-BY-4.0 |
| `vgrdl` | GDP of the 400 German districts (Kreise), Statistikportal VGRdL | VGRdL-attribution |
| `us_gdp` | GDP and population of US metros 2013 (Leitão et al. 2016, edugalt/scaling) | GPL-3.0 |
| `us_roads` | road miles of US metros (Leitão et al. 2016, edugalt/scaling) | GPL-3.0 |
| `sec_<year>q<n>` (56 rows, files `sec_fsds_<year>q<n>.zip`, 2012q1–2025q4) | SEC Financial Statement Data Sets, one zip per quarter; about 5.5 GB in `data/raw/`. The report reduces them once to `data/derived/sec.rds`, keyed on the 56 hashes | public-domain-US-gov |
| `shalizi_pop`, `shalizi_gdp` | US metro population and real GDP 2006 (Shalizi 2011) | public-domain-BEA |

Waiting for Dryad API access: Sieg et al. 2009 (BMR of 695 mammals) and Naya et al. 2018 (458 species). Their bibliography entries exist; their `sources.tsv` rows are still missing. Dryad downloads need an API account: create it via ORCID on datadryad.org (My account, API account) and store `DRYAD_CLIENT_ID` and `DRYAD_CLIENT_SECRET` in `~/.secrets/dryad.env`. Tokens last 10 hours. `make data` fetches a token only if the TSV has a `datadryad.org` row.

Rejected: `companyfacts.zip` and the EDGAR full index. SEC regenerates them, so their hashes drift; only the quarter zips are pinned. Only open data; no Compustat or CRSP.

## Findings: cities (plan 2)

Exponents β from log-log fits, 95 % CI, country fixed effects for the OECD data. Details, drops and criticism are in the report.

| Fit | β | 95 % CI |
|---|---|---|
| Model, α = 0.667: network | 0.830 | 0.826–0.834 (theory 5/6) |
| Model, α = 0.667: encounters | 1.17 | 1.16–1.17 (theory 7/6) |
| Model, α = 1: encounters | 1.00 | 1.00–1.01 |
| OECD GDP, 562 FUAs, 33 countries, 2020 | 1.11 | 1.09–1.14 |
| OECD patents, 427 FUAs, 2021 | 1.35 | 1.24–1.46 |
| OECD built-up area, 562 FUAs, 2020 | 0.84 | 0.82–0.85 |
| US GDP 2013 (381 metros) | 1.11 | 1.09–1.14 |
| US road miles 2013 (460 metros) | 0.85 | 0.81–0.88 |
| German Kreise GDP 2020 (400) | 1.042 | 0.993–1.091 |
| German Kreise GDP 2024 (400) | 1.053 | 1.005–1.102 |
| German FUAs GDP 2020 (54) | 1.069 | 0.997–1.140 |

- The OECD GDP interval excludes 1 and 7/6. Patents are steeper and less certain. Built-up area holds 5/6 but not 2/3.
- German Kreise, every complete year 2000–2024: β stays between 1.04 and 1.06. The CI's lower bound sits at 0.99–1.00 every year; the CI holds 1 in 21 of 25 years. The data cannot separate the German exponent from 1. Neither the year nor the delineation moves it noticeably: in 2020 Kreise and FUAs show no detectable difference, and they differ in coverage too (Kreise include rural Germany, FUAs only cities).
- Leitão et al. 2016: with fluctuations that grow with size (δ near 1.5 to 1.9), the ML fits move a little. Only the roads δ interval excludes 2.
- Shalizi 2011: population explains about 25 % of the variance in GDP per head (R²).

## Reports

Code lives in `analysis/R/<report>.R` and is read with `knitr::read_chunk`. The `.qmd` files hold prose and empty labelled chunks only.

- Change German and English together. `tests/reports.rs` checks anchors and chunks.
- Every number in the prose comes from inline R.
- Typed qualitative claims are guarded by `stopifnot`, so a data change fails the render.
- Cite with `[@key]` from `analysis/references.bib`. Add a reference only after resolving its DOI at doi.org (Crossref or DataCite); a dataset without a DOI gets an `@misc` entry with `url` and `urldate`. `tests/sources.rs` requires a DOI or URL per entry.
