# Scaling – design

Status: agreed with Jens on 2026-12-17 in the network-success-sim session. Next step: implementation plan.

## Intent

The second volume of a complexity-science series. The first volume is network-success-sim (https://network.solytics.de), which covers Barabási's networks. This one covers Geoffrey West's scaling theory (*Scale*, 2017), with Bettencourt, Brown and Enquist. Why: scaling belongs to complexity science just as networks do. West explains scaling through networks: blood vessels, roads, supply lines. That is the bridge between the two volumes.

## Goals

- Reproduce West's three domains as simulations and check each one against **real open data**:
  1. **Organisms:** a fractal supply network yields metabolic rate ∝ M^¾ (Kleiber; West, Brown & Enquist 1997). Bigger animals live slower and longer.
  2. **Cities:** an interaction model of agents meeting in space yields β ≈ 1.15 for socio-economic outputs and ≈ 0.85 for infrastructure (Bettencourt 2013; Bettencourt et al. 2007). Bigger cities run faster.
  3. **Companies:** sublinear returns per head, and a death risk that does not depend on age (Daepp, Hamilton, West & Bettencourt 2015; half-life about 10 years). Companies behave like organisms, not cities, and therefore die.
  4. **Common thread:** the growth equation dm/dt = a·m^b − c·m. With b < 1 growth stops; with b > 1 it ends in a finite-time singularity with ever faster innovation cycles.
- Each finding carries its source and the criticism of it, above all city delineation (Leitão et al. 2016; Arcaute et al. 2015) and the sensitivity of patent scaling.

## Non-goals

- No claim that the simulation proves anything about the real world. The data reports do the checking.
- Paid data (Compustat, CRSP) is out.

## Anti-goals

- Anything that measures in the web app. The app is for watching only, as in volume 1.
- Presenting West's exponents as settled when the data or the literature dispute them.

## Constraints (carried over from network-success-sim)

- Stack: Rust (krABMaga where agent-based) runs **only in Docker**; wasm `webcore/`; Vue 3, Vite, Tailwind, Observable Plot and KaTeX UI; R/Quarto reports; vitest and Rust tests. Tests come first.
- Findings come from headless runs + CSV + R. The web app is for watching, never for measuring.
- German and English everywhere: texts in `content/*.{de,en}.toml`, reports in `analysis/` and `analysis/en/`.
- Prerendered pages per URL (SEO), published via `make publish` to its own site repo. Proposed address: **scaling.solytics.de**. Volume 1 and volume 2 link to each other.
- Same audience, structure (tour, explore, reports) and look as volume 1, so the two read as one series.
- No commits without Jens's go. Rust never on the host.

## Approaches (how to build it)

1. **Copy and adapt network-success-sim** (chosen; Claude's call, since Jens handed over the how). Take Makefile, Docker, webcore, ui shell, prerender, content tests and report setup, then replace the model. Fastest, and the series looks the same. The cost is duplicated UI code across two repos.
2. Extract a shared series template or package first, then build both volumes on it. This is cleaner long-term, but it delays volume 2 and puts the live volume 1 at risk. Revisit at volume 3.
3. A monorepo with both volumes. Rejected, because Jens asked for its own repo.

## Data (researched 2026-12-17; download routes still to verify)

**Organisms**
- Sieg et al. 2009, Dryad doi:10.5061/dryad.712: BMR and body mass of 695 mammal species.
- Naya et al. 2018, Dryad doi:10.5061/dryad.8350667: 458 species, plus ambient temperature.
- R package `asbio`, dataset `savage`: about 1,000 observations after Savage et al. 2004.
- AnimalTraits (Scientific Data 2022, s41597-022-01364-9): mass and metabolic rate across terrestrial animals.

**Cities**
- OECD Metropolitan Database: 649 FUAs with ≥ 250k inhabitants, one consistent delineation, with GDP and employment; also on DBnomics `OECD/DSD_FUA_ECO@DF_ECONOMY`. Open: are patents available per FUA?
- Germany: Statistikportal VGRdL, GDP of all districts 1992–2023 (Excel); INKAR (BBSR) for more indicators. No patent indicator found yet.
- USA: Shalizi's urban-scaling page (stat.cmu.edu/~cshalizi/urban-scaling), with metro GDP and income CSV; BEA/Census as primary sources. Bettencourt's original data was not found as a package.
- Criticism with data: Leitão et al. 2016, *Is this scaling nonlinear?*, R. Soc. Open Sci. 3:150649, 15 datasets; code and data on Gerlach's page (amaral.northwestern.edu/people/gerlach/scaling-nonlinear). Also the 21,280-city study (arXiv 2412.02299).

**Companies**
- SEC EDGAR: Financial Statement Data Sets and the companyfacts bulk archive. Revenue, income and assets of all US listed companies, machine-readable from about 2009.
- Gaps:
  - Employee counts are rarely tagged in XBRL. Use revenue against assets, or parse 10-K text.
  - "Death" means a company stopped filing. With 16 years of data and a half-life of about 10 years the data is heavily right-censored, so use survival methods and say so in the report.
- Reference: Daepp et al. 2015, J. R. Soc. Interface (Compustat, 1950–2009, about 25k firms).

## Decided

- Scope: organisms, cities and companies, plus the growth equation as the common thread.
- Simulations plus real open data, with the criticism inside the reports.
- Its own repo; stack, audience and look follow volume 1.

## Left to the builder / next session

- Run a builder check of this doc. Then write the implementation plan and the chapter list for the tour.
- Verify every download route and licence above, and every reference before it goes into `references.bib`.
- Choose a model per domain: WBE network geometry (constructive rather than agent-based), Bettencourt's interaction ABM, and a company growth and death model.
- Domain and site repo naming (`Solytics/scaling-sim-site`?) need Jens's go before anything is created outside this machine.
