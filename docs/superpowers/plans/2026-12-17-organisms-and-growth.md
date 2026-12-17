# Plan 1: Organisms and the growth equation – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Headless Rust models for the WBE supply network and the growth equation dm/dt = a·m^b − c·m, checked against open animal data in two German/English Quarto reports.

**Architecture:** Pure Rust, no krABMaga (WBE is constructive, the growth equation an ODE). A clap CLI writes CSV to `data/`; `make data` downloads open datasets to `data/raw/` and checks their SHA-256; R/Quarto reports in `analysis/` (code once in `analysis/R/`) do all fitting. No web app in this plan.

**Tech Stack:** Rust 1.100 (edition 2024, `clap` 4) in Docker; R (tidyverse, here, knitr), Quarto on the host.

**Spec:** `docs/superpowers/specs/2026-12-17-scaling-design.md`. Template repo: `~/repos/network-success-sim` (called *vol 1* below). Read its `CLAUDE.md` quirks before copying a file.

## Builder check of the spec (2026-12-17)

1. **Scope is four plans, not one.** This plan: scaffold + organisms + growth equation. Then: Plan 2 cities (interaction ABM, OECD FUA, Shalizi, Leitão), Plan 3 companies (EDGAR survival), Plan 4 web app (webcore, tour, prerender, publish). Each yields working, tested output on its own; vol 1 grew the same way.
2. **Dryad blocks scripted downloads.** The API wants a bearer token (401), the web route returns 403. Decision (Jens, 2026-12-17): use a Dryad API account. Jens creates it (Dryad login via ORCID, then *My account* → API account). He stores `DRYAD_CLIENT_ID` and `DRYAD_CLIENT_SECRET` in `~/.secrets/dryad.env`. `make data` fetches a token (`POST https://datadryad.org/oauth/token`, `grant_type=client_credentials`; valid 10 h) and then Sieg (file 21718) and Naya (file 36646). Further sources, all verified to download without a token:
   - AnimalTraits, Zenodo 10.5281/zenodo.6468938, CC0: 1,184 rows with mass and metabolic rate, 7 classes.
   - `asbio::savage` (Savage et al. 2004, West's own compilation): 1,006 mammal rows, 625 species. Taken from the CRAN source tarball, GPL ≥ 2; no package install.
   - AnAge (HAGR), CC BY 3.0: 1,023 mammals with adult mass and maximum longevity.
3. **The data dispute ¾.** OLS on log–log, raw rows, first look:
   - AnimalTraits mammals: slope 0.67.
   - All classes pooled: slope 1.03. This artefact mixes endotherms and ectotherms at different temperatures, so fit per class only.
   - AnAge mammal lifespan: slope 0.16, not ¼.
   
   The organisms report leads with this dispute (White & Seymour 2003; Kolokotrones et al. 2010; Savage et al. 2008 on finite size), as the spec's anti-goal demands.
4. **WBE needs no krABMaga.** The Docker image drops fontconfig and the wasm tooling; Plan 4 adds them back.

## Global Constraints

- Rust runs only in Docker (`compose.yaml`, service `rust`, profile `dev`). Never install rustup on the host. Docker is the build tool, not a backend.
- Deployment is a static site, as in vol 1: the Rust core compiled to WebAssembly, prerendered pages and the reports on GitHub Pages. No server (Plan 4).
- Findings come from headless runs + CSV + R. The web app is for watching, never for measuring.
- Tests first. No commits without Jens's go: every "Commit" step below waits for his go; ask once per task.
- German and English: reports in `analysis/<r>.qmd` and `analysis/en/<r>.qmd`, code once in `analysis/R/<r>.R`, one `## ---- label` section per chunk.
- Only open data. Record source, licence and download date for every dataset (`analysis/sources.tsv`).
- Add only references verified against Crossref. The DOIs in Task 5 were verified on 2026-12-17.
- Never present ¾ (or ¼) as settled: every fitted exponent is shown with its 95 % CI next to ⅔ and ¾.
- Docker subnet `10.89.49.0/24` (vol 1 uses .48, web-game .47; the host has no free default pools).

## Review Focus

1. **Several rows per species** (Savage marks repeats in `Notes`, AnimalTraits has several studies per species). Expect one point per species: fit on per-species geometric means. Task 7 prints rows and species before and after.
2. **Non-positive or missing mass or rate** in the raw data. Drop such rows before `log()`, report how many, and `stopifnot()` that all fitted values are finite. Task 7.
3. **Classes pooled into one fit.** Expect per-class exponents, never one pooled slope. Task 7 fits by `class`, and the pooled 1.03 appears only as the warning example.
4. **An upstream file changes** (AnAge serves only its latest release; CRAN moves old tarballs to `Archive/`). Expect `make data` to fail loudly on a hash mismatch, never to fit silently on new data. Task 5.
5. **Growth near the singularity or with m₀ ≤ 0.** Expect a stop at the cap close to the analytic t*, no NaN or overshoot, and a panic naming m₀ for m₀ ≤ 0. Task 2 tests both.

---

### Task 1: Scaffold (Docker, Cargo, Makefile)

**Files:**
- Create: `Dockerfile`, `compose.yaml`, `Makefile`, `.gitignore`, `Cargo.toml`, `src/lib.rs`, `src/main.rs`, `tests/cli.rs`

**Interfaces:**
- Produces: crate `scaling_sim` (lib + bin `scaling_sim`); `make image`, `make test`.

- [ ] **Step 1: Copy and trim vol 1's toolchain files.**
  - `Dockerfile`: `FROM rust:1.100-bookworm` plus `rustup component add rustfmt`, and the `CARGO_HOME=/cargo CARGO_TARGET_DIR=/target` block. Leave out fontconfig, wasm-bindgen and binaryen.
  - `compose.yaml`: `name: scaling-sim`, only the `rust` service (profile `dev`, `user: "${UID:-1000}:${GID:-1000}"`, volumes `.:/app`, `cargo`, `target`), and the network `subnet: 10.89.49.0/24` with its "why" comment.
  - `Makefile`: `RUN := docker compose run --rm rust`, plus the targets `image` and `test` (`$(RUN) cargo test --release`).
  - `.gitignore`: `/target`, `/data`, `/analysis/*.html`, `/analysis/*_files`, `/analysis/en/*.html`, `/analysis/en/*_files`.
- [ ] **Step 2: Write `Cargo.toml`.** Package `scaling_sim`, edition 2024, `default-run = "scaling_sim"`, dependency `clap = { version = "4", features = ["derive"] }`.
- [ ] **Step 3: Write the failing test** `tests/cli.rs::help_lists_subcommands`. It runs `env!("CARGO_BIN_EXE_scaling_sim")` with `--help` and asserts that stdout contains `growth`, `cycles` and `wbe`.
- [ ] **Step 4: Build the image, then run the test.** Run `make image && make test`. Expected: FAIL, because there are no subcommands yet.
- [ ] **Step 5: Implement** a clap `#[derive(Subcommand)] enum Cmd { Growth(GrowthArgs), Cycles(CyclesArgs), Wbe(WbeArgs) }` in `src/main.rs`, with empty argument structs and bodies that do nothing. `src/lib.rs` is empty for now.
- [ ] **Step 6: Run `make test`.** Expected: PASS.
- [ ] **Step 7: Commit** (after Jens's go): `git add -A && git commit -m "Scaffold: Rust in Docker, CLI skeleton"`

### Task 2: Growth equation

**Files:**
- Create: `src/growth.rs`, `tests/growth.rs`
- Modify: `src/lib.rs` (`pub mod growth;`)

**Interfaces:**
- Produces:
  - `pub struct Growth { pub a: f64, pub b: f64, pub c: f64 }`
  - `impl Growth`:
    - `fn rate(&self, m: f64) -> f64`
    - `fn asymptote(&self) -> Option<f64>`: `(a/c)^(1/(1−b))` when `b < 1 && c > 0`.
    - `fn blowup_time(&self, m0: f64) -> Option<f64>`: `m0^(1−b) / (a(b−1))` when `b > 1 && c == 0`.
  - `pub fn integrate(g: &Growth, m0: f64, dt: f64, t_max: f64, m_cap: f64) -> Vec<(f64, f64)>`: points `(t, m)`, starting with `(0, m0)`. Stops at `t_max` or at the first `m >= m_cap`. Panics `"m0 must be > 0, got {m0}"` if `m0 <= 0`.
  - `pub struct Cycle { pub start: f64, pub m_start: f64, pub duration: f64 }`
  - `pub fn cycles(g: &Growth, m0: f64, factor: f64, count: usize) -> Vec<Cycle>`: cycle k starts at `m_k` and ends when m reaches `factor · m_k`. That end is the next cycle's start (West's innovation resets: each cycle needs a new innovation to restart growth).

- [ ] **Step 1: Write the failing tests** in `tests/growth.rs`. Use `dt = 1e-3` unless stated.
  - `sublinear_levels_off`: a=1, b=0.75, c=0.1, m0=1. `asymptote() == Some(1e4)` (relative error 1e-9), and m at t=200 is within 1 % of 1e4.
  - `matches_west_2001_solution`: same Growth. At t ∈ {5, 20, 60} the value matches `M·(1 − (1 − (m0/M)^¼)·e^(−c t/4))⁴`, M=1e4, relative error 1e-4.
  - `linear_is_exponential`: a=1, b=1, c=0.5, m0=2. At t=4, m = 2·e² within 1e-4 relative.
  - `superlinear_blows_up_in_finite_time`: a=1, b=1.25, c=0, m0=1, cap 1e12, t_max 10. `blowup_time(1.0) == Some(4.0)`; the last t is within 0.01 of 4.0; every m is finite.
  - `cycles_shorten_geometrically`: a=1, b=1.25, c=0, m0=1, factor=10, count=6. Each `duration[k+1]/duration[k]` is within 1 % of 10^(−0.25). Each `m_start[k+1]` is within 1 % of 10·`m_start[k]`. Each `start[k+1]` equals `start[k] + duration[k]`.
  - `#[should_panic(expected = "m0 must be > 0")] rejects_nonpositive_mass`: `integrate(.., 0.0, ..)`.
- [ ] **Step 2: Run `make test`.** Expected: FAIL to compile (`growth` missing).
- [ ] **Step 3: Implement `src/growth.rs`.** Use RK4 with an adaptive step: `h = min(dt, 0.01·m/|rate(m)|)`, so a step never grows m by more than about 1 %. Fixed-step RK4 overshoots near the singularity. `cycles` calls `integrate` with `m_cap = factor·m_k` and `t_max = f64::INFINITY`.
- [ ] **Step 4: Run `make test`.** Expected: PASS.
- [ ] **Step 5: Commit**: `git commit -m "Growth equation: plateau, exponential, finite-time singularity, cycles"`

### Task 3: WBE supply network

**Files:**
- Create: `src/wbe.rs`, `tests/wbe.rs`
- Modify: `src/lib.rs` (`pub mod wbe;`)

**Interfaces:**
- Produces:
  - `pub struct Tree { pub branching: u32, pub levels: u32, pub poiseuille: u32 }`. Levels run 0 (aorta) to `levels` (capillaries). The capillary has radius = length = 1. From the capillaries upward, length grows by n^(1/3) per level (space-filling). Radius grows by n^(1/3) for the lowest `poiseuille` levels (Poiseuille flow) and by n^(1/2) above them (pulsatile, area-preserving). The level counted is the step from level k to k+1, with `levels − k ≤ poiseuille` meaning Poiseuille.
  - `impl Tree`:
    - `fn capillaries(&self) -> f64`: n^levels; the metabolic rate B, at fixed flow per capillary.
    - `fn volume(&self) -> f64`: Σₖ nᵏ·π·rₖ²·lₖ; the blood volume, ∝ body mass M (WBE assumption).
    - `fn circulation_time(&self) -> f64`: volume / capillaries.

- [ ] **Step 1: Write the failing tests** in `tests/wbe.rs`. Add a test helper `slope(f, n, N, p) = ln(f(N+1)/f(N)) / ln(V(N+1)/V(N))`. The values below were computed from the same formulas in Python on 2026-12-17.
  - `area_preserving_tends_to_three_quarters`: n=2, p=0. The capillaries slope is within 1e-3 of 0.75 at N=40, and below 0.71 at N=5 (value 0.6997).
  - `branching_ratio_does_not_matter`: n=3, p=0, N=40. The slope is within 1e-3 of 0.75.
  - `poiseuille_levels_raise_small_trees`: n=2, p=8. The slope is above 0.81 at N=10 (value 0.8163) and within 1e-3 of 0.75 at N=80.
  - `pure_poiseuille_is_near_linear`: n=2, N=40, p=N. The slope is above 0.95 (value 0.966).
  - `circulation_time_tends_to_quarter`: n=2, p=0, N=40. The `circulation_time` slope is within 1e-3 of 0.25.
  - `single_level_tree`: n=2, levels=0. `capillaries()==1`, `volume()==π`.
- [ ] **Step 2: Run `make test`.** Expected: FAIL to compile.
- [ ] **Step 3: Implement `src/wbe.rs`.** Loop from the capillary upward. Use plain `f64`: n=3, N=80 stays below 1e39.
- [ ] **Step 4: Run `make test`.** Expected: PASS.
- [ ] **Step 5: Commit**: `git commit -m "WBE network: capillaries, blood volume, circulation time"`

### Task 4: CLI and CSV export, `make sim`

**Files:**
- Create: `src/export.rs`, `tests/export.rs`
- Modify: `src/main.rs`, `src/lib.rs`, `Makefile`

**Interfaces:**
- Consumes: `growth::{Growth, integrate, cycles}`, `wbe::Tree`.
- Produces:
  - `export::write_growth_csv(rows: &[(f64, f64)], b: f64, out: &mut impl Write)` writes the header `b,t,m`.
  - `export::write_cycles_csv(c: &[Cycle], b: f64, out)` writes `b,cycle,start,m_start,duration`.
  - `export::write_wbe_csv(branching: u32, poiseuille: u32, max_levels: u32, out)` writes `branching,poiseuille,levels,capillaries,volume,time`, one row per levels = 0..=max_levels.
  - CLI subcommands:
    - `growth --a --b --c --m0 --dt --t-max --m-cap --every <k> --out`. `--every` keeps every k-th point plus the last.
    - `cycles --a --b --m0 --factor --count --out`
    - `wbe --branching --poiseuille --max-levels --out`
  
  The CLI creates parent directories, like vol 1's `create()`.
- `make sim` writes to `data/growth/` and `data/organisms/`:
  - `data/growth/b{0.75,1,1.25}.csv`: a=1, c=0.1 for b<1; c=0 for b=1.25; c=0.5 for b=1.
  - `data/growth/cycles.csv`: b=1.25, factor 10, count 8.
  - `data/organisms/wbe_n2_p{0,4,8}.csv` and `wbe_n3_p0.csv`, max-levels 60.

- [ ] **Step 1: Write the failing tests** in `tests/export.rs`.
  - Each writer's header row is exact.
  - `write_wbe_csv(2, 0, 3, …)` has 5 lines, and its `levels=0` row is `2,0,0,1,3.14159…`.
  - `cli_writes_growth_csv`: run the binary with `growth --b 0.75 --a 1 --c 0.1 --m0 1 --t-max 1 --dt 0.1 --out <tmpdir>/x/g.csv`. The file exists and its first data row is `0.75,0,1`.
- [ ] **Step 2: Run `make test`.** Expected: FAIL.
- [ ] **Step 3: Implement** the writers, the CLI wiring, and the `sim` Makefile target (one `$(RUN) sh -c '…'`, as in vol 1).
- [ ] **Step 4: Run `make test && make sim`.** Expected: PASS, and `ls data/growth data/organisms` shows 4 + 4 files.
- [ ] **Step 5: Commit**: `git commit -m "CLI and CSV export; make sim"`

### Task 5: Open data, sources and references

**Files:**
- Create: `analysis/sources.tsv`, `analysis/references.bib`, `tests/sources.rs`
- Modify: `Makefile` (target `data`)

**Interfaces:**
- Produces:
  - `analysis/sources.tsv`, tab-separated, with the header `id	file	url	licence	bib	downloaded	sha256`.
  - `make data` writes `data/raw/<file>` for every row and exits non-zero on any hash mismatch.

- [ ] **Step 1: Write the failing test** `tests/sources.rs::every_source_is_complete`. For each row in `analysis/sources.tsv`:
  - it has 7 non-empty fields;
  - `downloaded` matches `YYYY-MM-DD`;
  - `sha256` is 64 lowercase hex characters;
  - `url` starts with `https://`;
  - `@…{<bib>,` occurs in `analysis/references.bib`.
  
  Add `every_reference_has_a_doi`: every `@…{` entry in `references.bib` has a `doi` field, so each one can be checked against Crossref.
- [ ] **Step 2: Run `make test`.** Expected: FAIL (files missing).
- [ ] **Step 3: Write `analysis/sources.tsv`** with these rows, all downloaded 2026-12-17:

  | id | file | url | licence | bib | sha256 |
  |---|---|---|---|---|---|
  | animaltraits | `animaltraits.csv` | `https://zenodo.org/api/records/6468938/files/observations.csv/content` | CC0-1.0 | herberstein2022 | `151a77e6e9d6c27878e7c94321b3d686b81088d4845c0a510fcdb0d3a45fb44d` |
  | anage | `anage.zip` | `https://genomics.senescence.info/species/dataset.zip` | CC-BY-3.0 | demagalhaes2009 | `e3ddb66e32e973a79932859ba53013e8f60d957c6ec01c6eb573e3ea3018d630` |
  | savage | `asbio_1.13-1.tar.gz` | `https://cloud.r-project.org/src/contrib/asbio_1.13-1.tar.gz` | GPL-2.0-or-later | savage2004 | `c1cb54db6db47c77b2546d5c0da2aba6d25a9cc463712bcf59b404fec1917b2c` |
  | sieg | `sieg2009.xls` | `https://datadryad.org/api/v2/files/21718/download` | CC0-1.0 | sieg2009 | from the first download |
  | naya | `naya2018.xlsx` | `https://datadryad.org/api/v2/files/36646/download` | CC0-1.0 | naya2018 | from the first download |

  The Makefile sends `Authorization: Bearer $$token` to every `datadryad.org` URL. The Dryad files have no known hash yet. If `~/.secrets/dryad.env` does not exist when Task 5 runs, commit the three open rows first and stop: ask Jens. The two Dryad rows follow once his account exists. Download them once, inspect them (sheet names, columns, row count: Sieg 695 species, Naya 458), then pin `sha256` and `downloaded`.

- [ ] **Step 4: Write `analysis/references.bib`** with these keys, all verified against Crossref on 2026-12-17:

  | key | DOI |
  |---|---|
  | west1997 | 10.1126/science.276.5309.122 |
  | west2001 | 10.1038/35098076 |
  | savage2004 | 10.1111/j.0269-8463.2004.00856.x |
  | savage2008 | 10.1371/journal.pcbi.1000171 |
  | white2003 | 10.1073/pnas.0436428100 |
  | kolokotrones2010 | 10.1038/nature08920 |
  | kleiber1932 | 10.3733/hilg.v06n11p315 |
  | herberstein2022 | 10.1038/s41597-022-01364-9 |
  | demagalhaes2009 | 10.1111/j.1474-9726.2008.00442.x |
  | bettencourt2007 | 10.1073/pnas.0610172104 |
  | sieg2009 | 10.1086/606023 |
  | naya2018 | 10.1086/698372 |

  Take author, title, journal, volume and pages from `curl https://api.crossref.org/works/<doi>`.
- [ ] **Step 5: Add the `data` target to the Makefile.** For each row after the header: `curl -fsSL -o data/raw/$file $url`, then `echo "$sha  data/raw/$file" | sha256sum -c -`. Read the rows with `while IFS=$$'\t' read -r id file url lic bib date sha`. Before the loop: `. ~/.secrets/dryad.env` and fetch the token with `curl -fsS -X POST https://datadryad.org/oauth/token -d grant_type=client_credentials -d client_id=… -d client_secret=…`, parsing `access_token` with `sed`. Never echo the secret or the token. A missing `dryad.env` stops `make data` with the message "Dryad API account missing: see CLAUDE.md".
  
  Comment above the target: on a mismatch, inspect the new file, then update `sha256` and `downloaded` together. AnAge serves only its latest release. A CRAN 404 means the tarball moved to `…/src/contrib/Archive/asbio/`.
- [ ] **Step 6: Run `make test && make data`.** Expected: PASS, with three `OK` lines.
- [ ] **Step 7: Commit**: `git commit -m "Open data: sources with licence, date and hash; verified references"`

### Task 6: Report setup and growth report (de + en)

**Files:**
- Create:
  - `analysis/R/common.R`: copy from vol 1 unchanged.
  - `analysis/partials/{legal.de,legal.en,mathjax}.html`: copy from vol 1 unchanged.
  - `analysis/R/growth.R`, `analysis/growth.qmd`, `analysis/en/growth.qmd`
  - `tests/reports.rs`
- Modify: `Makefile` (`REPORTS := growth`, target `report` without the `web/` copy)

**Interfaces:**
- Produces: `REPORTS` in `tests/reports.rs` and in `Makefile`, extended in Task 7.

- [ ] **Step 1: Write the failing test** by copying vol 1's `tests/reports.rs`, then:
  - set `const LANGS = ["de", "en"]` locally;
  - set `REPORTS = ["growth"]`;
  - drop `app_links_land_on_an_anchor_in_their_language` (no app yet; Plan 4 restores it);
  - keep `languages_share_anchors_and_chunks` and `code_lives_in_one_r_file`.
- [ ] **Step 2: Run `make test`.** Expected: FAIL (qmd missing).
- [ ] **Step 3: Write `analysis/R/growth.R`** with these chunks:
  - `setup`: libraries, colours and theme as in vol 1's `ba_powerlaw.R`; read `data/growth/*.csv`.
  - `plateau`: m(t) for b=0.75 against the analytic West 2001 curve.
  - `three-regimes`: m(t) for b ∈ {0.75, 1, 1.25} on a log y axis, with the blow-up time t*=4 marked.
  - `cycles`: cycle duration against cycle index on a log axis, with the fitted ratio next to 10^(−¼).
- [ ] **Step 4: Write the German and English prose** in `analysis/growth.qmd` and `analysis/en/growth.qmd`. Use vol 1's front matter, with `bibliography: references.bib` and the partials.
  - Open with the question, the answer and what you see.
  - Sections: `{#equation}`, `{#plateau}`, `{#singularity}`, `{#cycles}`, `{#limits}`.
  - `{#limits}` says that the cycle model is West's argument, not a fitted one (cite west2001 and bettencourt2007).
- [ ] **Step 5: Run `make test && make report`.** Expected: PASS, with `analysis/growth.html` and `analysis/en/growth.html` rendered without warnings.
- [ ] **Step 6: Commit**: `git commit -m "Growth report in German and English"`

### Task 7: Organisms report (de + en)

**Files:**
- Create: `analysis/R/organisms.R`, `analysis/organisms.qmd`, `analysis/en/organisms.qmd`
- Modify: `tests/reports.rs` and `Makefile`: `REPORTS` gets `organisms`.

**Interfaces:**
- Consumes:
  - `data/organisms/wbe_*.csv` (Task 4);
  - `data/raw/{animaltraits.csv, anage.zip, asbio_1.13-1.tar.gz, sieg2009.xls, naya2018.xlsx}` (Task 5); read the Excel files with `readxl`: read AnAge with `unz()`, Savage with `untar(files = "asbio/data/savage.rda")` and `load()`.

- [ ] **Step 1: Add `organisms` to `REPORTS`** in the test, then run `make test`. Expected: FAIL.
- [ ] **Step 2: Write `analysis/R/organisms.R`** with these chunks:
  - `setup`: read all sources.
  - `clean`: per source, drop rows with mass or rate ≤ 0 or NA; collapse to per-species geometric means. Keep counts of raw rows, dropped rows and species in one tibble that the prose quotes. Then `stopifnot(all(is.finite(log(c(mass, rate)))))`.
  - `network`: local exponent of capillaries against volume per tree level, for `wbe_n2_p{0,4,8}` and `wbe_n3_p0`. Shade the range of levels that spans the six decades of mass in the data: with V ∝ n^(4N/3), that is ΔN = ¾·log₂(10⁶) ≈ 15 levels for n=2.
  - `kleiber`: log–log scatter per class, with an OLS slope and 95 % CI each (`confint(lm(...))`). Show the mammal fits from Savage, Sieg and Naya, and AnimalTraits per class, side by side, with ⅔ and ¾ reference lines.
  - `curvature`: the same mammal fit with a quadratic term in log M, after Kolokotrones 2010; report the term and its CI.
  - `pooled-trap`: the pooled all-class slope beside the per-class slopes, to show why pooling misleads.
  - `lifespan`: AnAge mammal maximum longevity against adult mass, with slope, CI and the ¼ line. Add circulation time from the model for comparison.
- [ ] **Step 3: Write the German and English prose.** Sections:
  - `{#model}`: the WBE assumptions: space-filling, terminal units of fixed size, minimal energy;
  - `{#finite-size}`;
  - `{#kleiber}`;
  - `{#two-thirds}`: the ⅔ vs ¾ dispute (white2003, savage2004, kolokotrones2010);
  - `{#lifespan}`;
  - `{#criticism}`: West's model fixes ¾ only as the network grows without bound; real animals are finite (savage2008).
  
  Every exponent in the prose comes from inline R, never typed by hand.
- [ ] **Step 4: Run `make test && make report`.** Expected: PASS, with both HTML files rendered.
- [ ] **Step 5: Check by hand** that the rendered report states each fitted exponent with its CI and never calls ¾ settled.
- [ ] **Step 6: Commit**: `git commit -m "Organisms report: WBE network against three open datasets"`

### Task 8: README and CLAUDE.md

**Files:**
- Create: `README.md`
- Modify: `CLAUDE.md`

- [ ] **Step 1: Write `README.md`** in vol 1's form:
  - the research questions of all four domains, marking which plan delivers each;
  - the architecture;
  - a path table of the files that exist now;
  - `make image | test | sim | data | report`;
  - the data sources table, pointing to `analysis/sources.tsv`.
- [ ] **Step 2: Update `CLAUDE.md`.**
  - Add a `## Commands` line.
  - Add `## Quirks`:
    - the Docker subnet .49;
    - Dryad downloads need the API account in `~/.secrets/dryad.env` (token valid 10 h);
    - AnAge has no versioned URL, and CRAN moves old tarballs to Archive;
    - the vol 1 report rules: `read_chunk`, de/en together, cite only verified keys.
  - Short sentences, with the reason for each rule.
- [ ] **Step 3: Run `make test`.** Expected: PASS.
- [ ] **Step 4: Commit**: `git commit -m "README and CLAUDE.md for plan 1"`

---

## Later plans (outline, for Jens to confirm)

- **Plan 2 – Cities:**
  - Bettencourt's interaction ABM in Rust (krABMaga if agent-based);
  - checked against the OECD FUA (DBnomics), the German districts (VGRdL) and Shalizi's US metros;
  - Leitão's test on Gerlach's data.
  - Open: patents per FUA.
- **Plan 3 – Companies:**
  - growth and death model;
  - EDGAR companyfacts: revenue against assets, and Kaplan–Meier / Cox survival with right censoring stated.
- **Plan 4 – Web app:**
  - copy webcore, ui, prerender and publish from vol 1;
  - tour chapters (draft): 1 Why size matters, 2 The network inside you (WBE), 3 Mice and elephants (Kleiber, lifespan), 4 Growth stops (b < 1), 5 Cities run faster (β ≈ 1.15 / 0.85), 6 Companies die, 7 The singularity treadmill (b > 1, cycles), 8 Scaling and networks (link to vol 1);
  - domain `scaling.solytics.de` and site repo `Solytics/scaling-sim-site` need Jens's go.
