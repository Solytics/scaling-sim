# scaling-sim

Geoffrey West's scaling theory (organisms, cities, companies) as simulation plus checks against open data. Volume 2 of the series after `~/repos/network-success-sim`. Design: [docs/superpowers/specs/2026-12-17-scaling-design.md](docs/superpowers/specs/2026-12-17-scaling-design.md).

## Commands

- `make test`, `make sim` – Rust in Docker. `make data` – downloads and hash-checks `analysis/sources.tsv`; `make report` – Quarto/R renders German and English; both on the host. Overview: [README.md](README.md).

## Rules

- Rust runs only in Docker. Never install rustup on the host. Why: Jens's decision for network-success-sim, 2026-12-07; it applies here too.
- Findings come from headless runs + CSV + R. The web app is for watching, never for measuring.
- Tests first. No commits without Jens's go.
- Publish only via `make publish`. Only `web/` is public (it goes to the site repo); never push `data/`, `analysis/` or `docs/` there. Why: the site repo is world-readable and holds the raw data otherwise.
- `make publish`, pushes, Pages settings and DNS (`scaling.solytics.de`) need Jens's go each time. Why: these actions are public and hard to undo.
- Copy setup and conventions from network-success-sim (Makefile, Docker, webcore, ui, content tests, reports); read its CLAUDE.md quirks before copying.
- Only open data. Record source, licence and download date for every dataset.

## Quirks

- Host has no free Docker address pools → fixed subnet 10.89.49.0/24 in `compose.yaml` (network-success-sim uses .48, web-game .47). Do not prune others' networks.
- Dryad downloads need an API account. Jens creates it via ORCID on datadryad.org (My account, API account). Credentials go in `~/.secrets/dryad.env` as `DRYAD_CLIENT_ID` and `DRYAD_CLIENT_SECRET`; tokens last 10 h. Sieg 2009 and Naya 2018 wait for it: their bib entries exist, their `sources.tsv` rows do not. `make data` needs the TSV row to fetch a token.
- `make data` fails on a hash mismatch, on purpose. AnAge serves only its latest release, so a mismatch may mean a new release: inspect it, then update `sha256` and `downloaded` together.
- CRAN moves old tarballs to `src/contrib/Archive/asbio/`. A 404 on `asbio` means that.
- `analysis/R/growth.R` and `analysis/R/companies.R` repeat the `make sim` parameters (growth: a, c, m0; firms: a, b, c, sigma). Change both together, or the report describes other runs than the CSVs hold. `companies.R` checks only b and sigma against the CSVs; a and c are not in the CSVs and are not checked. The app repeats them too, with no test: `webcore/src/lib.rs` `Firms::new`, `ui/src/components/FirmsView.vue` (FLOOR, T_MAX), `GrowthView.vue` (a, c, m0; chapter 4 sets c = 0 in the story TOML) and `CityView.vue` (BUDGET). Change them with `make sim`, or the app shows another model than the report.
- Report code lives in `analysis/R/<report>.R`, read with `knitr::read_chunk`; the `.qmd` files hold prose and empty labelled chunks only. Change German and English together; `tests/reports.rs` checks anchors and chunks.
- Every number in the prose comes from inline R. Typed qualitative claims sit behind `stopifnot`, so a data change fails the render instead of printing a false sentence.
- Add a reference only after resolving its DOI at doi.org (Crossref or DataCite). A dataset without a DOI gets `@misc` with `url` and `urldate`. `tests/sources.rs` checks only that each entry has a `doi` or `url`, not that it is real. Why: unverified citations slip into reports.
- Reports load MathJax from `/mathjax`, which `make web` copies from npm. Opened outside the site they show TeX source.
- OECD FUA ids differ between datasets: DBnomics `OECD/DSD_FUA_DEMO@DF_AGE_SEX` (demography, not fetched) numbers US FUAs `USA001F`; economy, patents and land data use `USA01F`. A naive join gave β = 0.21. Join only within the fetched datasets. Population comes from GDP ÷ GDP per head. `cities.R` guards that one id names one city in every file.
- A DBnomics page holds at most 1000 series, hence the two area files (`oecd_area1`, `oecd_area2`).
- SEC answers 403 without a contact User-Agent. It lives in `~/.secrets/sec.env` as `SEC_USER_AGENT`. Jens writes that file himself: hooks block agents from writing to `~/.secrets`. Never read or print it, never put a contact address in the repo. `make data` stops with "SEC contact missing" if it is absent.
- SEC FSDS: 56 quarter zips (about 5.5 GB). `make data` skips files whose sha256 matches. Only quarter zips are pinned. `companyfacts.zip` and the EDGAR full index are regenerated, so their hashes drift. `companies.R` caches the reduced data in `data/derived/sec.rds`, keyed on the 56 hashes and `cache_version`; bump the version when `read_quarter` changes.
- GitHub Pages issued no HTTPS certificate for `scaling.solytics.de` for 30 min. Removing and re-adding the custom domain (Pages API `cname`) got it in 2 min.
- The `wasm-bindgen-cli` version in `Dockerfile` must equal the `=` pin in `webcore/Cargo.toml`. A mismatch breaks the generated JS glue at load time.
- Debian's binaryen 108 corrupts Rust 1.100 wasm; the image pins binaryen `version_133`. Bump both pins only together with a `make wasm` run.
- `make up` runs only from `~/repos/scaling-sim` (guard in the Makefile). A worktree would serve its own `web/` and clash with the fixed ports and subnet. `make url` prints the tunnel URL.
- `content/*.toml` repeats report numbers by hand. Update it after a report changes; no test compares them.
