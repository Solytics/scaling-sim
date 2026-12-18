# Companies Implementation Plan (Plan 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a growth-and-death model of companies and check it against SEC filings. The work covers a Rust simulation, data provenance and a German/English report.

**Architecture:**
- **Simulation.** A firm follows the growth equation with noise, dm = (a·m^b − c·m)dt + σ·m·dW, integrated in log m. It dies the first time m falls below a floor.
  - With b < 1 the firm stalls at a plateau m* = (a/c)^(1/(1−b)). The noise keeps pushing it towards the floor, so the hazard settles at a positive constant.
  - With b = 1 the firm grows away from the floor, and the hazard falls towards 0. Firms then behave like cities.
- **Outputs.** `make sim` writes one row per firm (age at death or censoring). In R, the report shows:
  - the model hazard by age;
  - how assets, income, costs and equity scale with revenue in SEC data;
  - the hazard by age of firms that stop filing 10-Ks.

**Tech Stack:** Rust 1.100 in Docker (no new crates). R/Quarto on the host, with tidyverse and the `survival` package, which is already installed.

**Spec:** `docs/superpowers/specs/2026-12-17-scaling-design.md` (goal 3, data → Companies). Predecessor: `docs/superpowers/plans/2026-12-17-cities.md`.

## Builder check (2026-12-18, before this plan)

1. **The model works without an agent framework.** A Python prototype ran 20 000 firms with m0 = 0.5, floor 0.25, dt 0.02, tmax 150 and seed 1. Each bin shows deaths ÷ at-risk ÷ bin width:

   | Run | a | c | σ | dead | Hazard 0–10 | 10–25 | 25–50 | 75–100 | 100–150 |
   |---|---|---|---|---|---|---|---|---|---|
   | b = 0.75 | 0.1 | 0.1 | 0.12 | 29.5 % | 0.0020 | 0.0039 | 0.0028 | 0.0018 | 0.0018 |
   | b = 0.75 | 0.1 | 0.1 | 0.16 | 70.8 % | 0.0104 | 0.0120 | 0.0080 | 0.0066 | 0.0056 |
   | b = 1 | 0.15 | 0.1 | 0.25 | 60.9 % | 0.0288 | 0.0145 | 0.0063 | 0.0020 | 0.0011 |

   - With b < 1 the hazard flattens at a positive value after a transient.
   - With b = 1 it falls by an order of magnitude.

   The model builds this in by construction, and the report says so.
2. **The source is SEC Financial Statement Data Sets (FSDS).** There is one zip per quarter at `https://www.sec.gov/files/dera/data/financial-statement-data-sets/YYYYqN.zip`.
   - **Stable hashes.** The files are static, and the last-modified date of 2024q4 is 2025-01-16.
   - **User-Agent.** sec.gov answers 403 without a contact User-Agent.
   - **Size.** 2012q1–2025q4 is 56 zips, about 5.5 GB.
   - **Why 2012.** Before mid-2011, small filers did not file XBRL, so coverage of 10-K filers is complete only from 2012.
   - **Rejected sources.**
     - `companyfacts.zip` is regenerated nightly.
     - The EDGAR full index (`form.idx`) was regenerated on 2026-12-12 for every year back to 1994.

     Neither keeps a stable hash.
3. **There are no employee counts.** `EntityNumberOfEmployees` occurs in 0 filings of 2024q4. Revenue is therefore the size variable. The report must say that the spec's "returns per head" cannot be tested on this data.
4. **First look.** OLS of log10 y on log10 revenue, using 10-K values for the fiscal year, revenue > $1 M and y > 0:

   | y | FY 2015 β (95 % CI) | FY 2023 β (95 % CI) |
   |---|---|---|
   | Assets | 0.954 (0.939–0.968), n 3372 | 0.883 (0.869–0.898), n 3500 |
   | Net income (> 0) | 0.918 (0.893–0.943), n 1748 | 0.886 (0.859–0.913), n 1754 |
   | Operating income (> 0) | 1.007 (0.984–1.031) | 1.009 (0.984–1.034) |
   | Costs and expenses | 0.919 (0.904–0.934), n 918 | 0.844 (0.827–0.861), n 943 |
   | Stockholders' equity (> 0) | 0.822 (0.804–0.841) | 0.790 (0.771–0.809) |

   - About 52 % of filers report a net loss, so log fits of income drop half the firms.
5. **Survival, first look.**
   - **Data.** 13 481 CIKs filed a 10-K in 2012–2025. A firm "lives" from its first filing year to its last. It "dies" if its last 10-K was filed before the last complete year.
   - **Cohorts entering 2013 or later (6405 firms).** The hazard is 0.138 at age 0 and 0.142 at age 1. From age 3 to age 9 it is 0.113, 0.108, 0.094, 0.106, 0.091, 0.100, 0.089. The half-life at ages ≥ 3 is about 6.7 years.
   - **Firms already filing in 2012.** Their calendar hazard falls from 0.087–0.101 (2013–2016) to 0.051–0.073 (2020–2023).
   - **Reading.** The hazard falls a little with age but stays far from 0. Daepp et al. found a half-life of about 10 years in Compustat data.
6. **Reference.** daepp2015 is 10.1098/rsif.2015.0120, verified on Crossref on 2026-12-18: Daepp, Hamilton, West and Bettencourt, "The mortality of companies", J. R. Soc. Interface, 2015.

## Global Constraints

- **Inherited.** Everything in Plans 1 and 2 still holds:
  - Rust only in Docker;
  - static wasm deployment in Plan 4;
  - findings from headless runs + CSV + R;
  - tests first;
  - German and English, with code once in `analysis/R/<r>.R`;
  - only open data, with source, licence, date and hash in `analysis/sources.tsv`;
  - no new crates;
  - SplitMix64 randomness;
  - references verified at doi.org, and `@misc` with `url` and `urldate` for datasets;
  - every exponent shown with its 95 % CI next to the model value and next to 1.
- **Commits.** No commits without Jens's go. A go for one branch does not extend to another.
- **SEC contact.** It lives only in `~/.secrets/sec.env` as `SEC_USER_AGENT`. Source that file. Never print it, commit it or write it into a file in the repo. Jens wrote the file himself on 2026-12-18.
- **Death.** In the data, death means "stopped filing 10-Ks". The report never calls it bankruptcy. It names the other exits: mergers, going private and deregistration.
- **Size.** In the data, size means revenue. The report never claims per-employee results.
- **Guards.** A `stopifnot` guard protects a stable fact, not a lucky interval edge. A typed claim that a difference is "significant" needs a test of the difference itself.

## Review Focus

1. **Missing contact.** If `~/.secrets/sec.env` is missing or empty, expect `make data` to stop before any request with "SEC contact missing: see CLAUDE.md". It must never send a request without a User-Agent (Task 3).
2. **A second run of `make data`.** It must not download 5.5 GB again. Expect a file whose hash matches to print `OK (cached)` and skip curl (Task 3).
3. **Loss-makers and zeros.** Negative or zero income cannot be logged. Expect such firms dropped, counted per variable, and the counts and loss share quoted in the prose. Expect `stopifnot(all(is.finite(...)))` on every fitted value (Task 4).
4. **Duplicate filings and amendments.** A CIK with a 10-K and a 10-K/A for the same year must count once. Use `10-K` rows only, and only the latest filing per CIK and fiscal year (Task 4).
5. **Censoring at the edge.** A firm whose last 10-K falls in the final data year is censored, not dead. The final year is computed from the data, never typed (Task 4).

---

### Task 1: Firm model (Rust)

**Files:**
- Create: `src/firm.rs`, `tests/firm.rs`
- Modify: `src/rng.rs` (add `next_normal`), `src/lib.rs` (`pub mod firm;`), `tests/city.rs` only if the RNG test lives there (keep the SplitMix64 reference vector untouched)

**Interfaces:**
- Produces:
  - `rng::SplitMix64::next_normal(&mut self) -> f64`: a standard normal draw by Box–Muller from two `next_f64` draws. Use `1.0 - next_f64()` inside the log, so the argument never reaches 0. Cache nothing: each call uses two draws.
  - `firm::FirmParams { a: f64, b: f64, c: f64, sigma: f64, m0: f64, floor: f64, dt: f64, t_max: f64 }`, with pub fields, `Debug` and `Clone`.
  - `firm::FirmLife { age: f64, dead: bool, mass: f64 }`. `age` is the death time, or `t_max` if the firm survived. `mass` is m at that moment.
  - `firm::simulate(p: &FirmParams, n: usize, seed: u64) -> Vec<FirmLife>`. One generator from `seed` drives firm 0, then firm 1, and so on. The step in x = ln m is x += (a·e^((b−1)x) − c − σ²/2)·dt + σ·√dt·ξ. The firm dies at the first step with x < ln floor, and its age is that step's time.
  - `simulate` panics with:
    - "b must be <= 1 (b > 1 has a finite-time singularity), got {b}";
    - "floor must be below m0, got floor {floor} >= m0 {m0}";
    - "n must be > 0, got 0".

- [ ] **Step 1: Write the failing tests** in `tests/firm.rs`.
  - **Test helper.** `hazard(lives, lo, hi)` = (deaths with lo ≤ age < hi) ÷ (firms with age ≥ lo) ÷ (hi − lo).
  - **Base parameters.** a = 0.1, b = 0.75, c = 0.1, m0 = 0.5, floor = 0.25, dt = 0.02, t_max = 150.
  - `normal_has_unit_moments`: 100 000 draws from seed 1 have a mean within 0.01 of 0 and a variance within 0.02 of 1.
  - `noise_free_firm_reaches_plateau`: σ = 0 and n = 10. No firm dies, and every `mass` lies within 1 % of (a/c)^(1/(1−b)) = 1.
  - `sublinear_firms_die_at_constant_rate`: σ = 0.16, n = 4000 and seed 1. `hazard(75, 150)` > 0.003 and `hazard(75, 150) / hazard(10, 25)` > 0.3.
  - `linear_firms_stop_dying`: b = 1, a = 0.15, σ = 0.25, n = 4000 and seed 1. `hazard(75, 150) / hazard(10, 25)` < 0.25.
  - `same_seed_same_firms`: equal arguments give equal output. Seeds 1 and 2 give different ages.
  - `superlinear_panics`, `floor_above_start_panics`, `zero_firms_panics`: use `#[should_panic(expected = …)]` with the messages above.
- [ ] **Step 2: Run `make test`.** Expected: FAIL, because the module is missing.
- [ ] **Step 3: Implement `next_normal` and `firm.rs`** to the signatures above.
- [ ] **Step 4: Run `make test`.** Expected: PASS. In release mode, the new tests should take under 30 s.
- [ ] **Step 5: Commit** (after Jens's go): `git commit -m "Firm model: noisy growth to a plateau, death below a floor"`

### Task 2: Firm CLI, CSV and `make sim`

**Files:**
- Modify: `src/main.rs`, `src/export.rs`, `Makefile` (`sim`), `tests/export.rs`, `tests/cli.rs`

**Interfaces:**
- Consumes: `firm::simulate`, `FirmParams`, `FirmLife` (Task 1).
- Produces:
  - `export::write_firm_csv(lives: &[FirmLife], p: &FirmParams, out: &mut impl Write) -> Result<()>`. The header is `b,sigma,firm,age,dead,mass`. `firm` is the index, and `dead` is `1` or `0`.
  - CLI `firms --a <f64> --b <f64> --c <f64> --sigma <f64> --m0 <f64, default 0.5> --floor <f64, default 0.25> --dt <f64, default 0.02> --t-max <f64, default 150> --n <usize> --seed <u64> --out <path>`.
  - The data files `data/firms/b0.75_s0.12.csv`, `data/firms/b0.75_s0.16.csv` and `data/firms/b1_s0.25.csv`.

- [ ] **Step 1: Write the failing tests.**
  - `tests/export.rs::firm_csv_has_header_and_rows`: two lives give 3 lines, starting with `b,sigma,firm,age,dead,mass`.
  - `tests/cli.rs::help_lists_subcommands` also expects `firms`.
- [ ] **Step 2: Run `make test`.** Expected: FAIL.
- [ ] **Step 3: Implement** `write_firm_csv`, the clap `Firms(FirmArgs)` arm and the `sim` lines. `rm -rf` also removes `data/firms`.
  - `$$B firms --a 0.1 --b 0.75 --c 0.1 --sigma 0.12 --n 20000 --seed 1 --out data/firms/b0.75_s0.12.csv`
  - `$$B firms --a 0.1 --b 0.75 --c 0.1 --sigma 0.16 --n 20000 --seed 1 --out data/firms/b0.75_s0.16.csv`
  - `$$B firms --a 0.15 --b 1 --c 0.1 --sigma 0.25 --n 20000 --seed 1 --out data/firms/b1_s0.25.csv`
- [ ] **Step 4: Run `make test && make sim`.** Expected: PASS. Each firm CSV has 20 001 lines.
- [ ] **Step 5: Commit** (after Jens's go): `git commit -m "Firm CLI and headless runs"`

### Task 3: SEC data sources and references

**Files:**
- Modify: `analysis/sources.tsv`, `analysis/references.bib`, `tests/sources.rs`, `Makefile` (`data`)

**Interfaces:**
- Produces:
  - `data/raw/sec_fsds_YYYYqN.zip` for the 56 quarters 2012q1–2025q4. Task 4 reads them by these names.
  - The bib keys `daepp2015` and `sec2025fsds` (`@misc`).

- [ ] **Step 1: Write the failing test.** `tests/sources.rs::company_sources_are_listed` checks that `sources.tsv` has the ids `sec_2012q1` … `sec_2025q4` (56 ids, generated in the test by year and quarter loops). It also checks that `references.bib` has `daepp2015` and `sec2025fsds`.
- [ ] **Step 2: Run `make test`.** Expected: FAIL.
- [ ] **Step 3: Change `make data`.**
  - **Cache.** If `data/raw/$file` exists and its sha256 matches, print `$file: OK (cached)` and skip curl. Otherwise download and check as now.
  - **SEC contact.** For URLs containing `sec.gov`:
    - If `~/.secrets/sec.env` is missing or `SEC_USER_AGENT` is empty, stop before the first request with `SEC contact missing: see CLAUDE.md`.
    - Otherwise send `User-Agent: $SEC_USER_AGENT` through the existing `-H @-` path, so the value never appears in the command line.
    - Source the file once, like `dryad.env`, and only when the TSV has a `sec.gov` URL.
  - **Pacing.** `sleep 0.2` after each SEC download, which stays under SEC's 10 requests per second.
  - Update the comment above `data`: the files are about 5.5 GB, and the cache is the reason they are kept.
- [ ] **Step 4: Append 56 rows to `sources.tsv`.**
  - URL: `https://www.sec.gov/files/dera/data/financial-statement-data-sets/YYYYqN.zip`
  - licence: `public-domain-US-gov` (SEC data is a US federal work)
  - bib: `sec2025fsds`
  - downloaded: `2026-12-18`

  | id | file | sha256 |
  |---|---|---|
  | sec_2012q1 | sec_fsds_2012q1.zip | 42ed1a5ecac978d4338bd51cd4bc15bf60cc821291eea492f8172fc4e803d5f6 |
  | sec_2012q2 | sec_fsds_2012q2.zip | 0dbb10aa316c674f07849a28e67a25a0a59bd6ef2bc214cd1800c8a2d2a05df6 |
  | sec_2012q3 | sec_fsds_2012q3.zip | a5b705fab7948837fc890d820c2b809d4afdb0ff1836129ad5a16127275f0ebf |
  | sec_2012q4 | sec_fsds_2012q4.zip | af6629de7547f5d75c85abf170550b9466768071fcd419d5fdf1a1d026436e98 |
  | sec_2013q1 | sec_fsds_2013q1.zip | 329f4e3e40c0351001037ad1dea3fd28c07100f6f6d6d64d5998ea01b060a790 |
  | sec_2013q2 | sec_fsds_2013q2.zip | 7cc764386ea9cb01d62e1a9f4fac38dc9c741e96886a953ddaad2def4eb489c7 |
  | sec_2013q3 | sec_fsds_2013q3.zip | c9134387b650a9194f14b3f832f16aa1a72255c20a0e0b954001a643933cc849 |
  | sec_2013q4 | sec_fsds_2013q4.zip | 7781ac25ddbd4f6eb8eb85e838656181fb06e8bc16b1dd5efccb9e21f8f5baa7 |
  | sec_2014q1 | sec_fsds_2014q1.zip | bf55481c6e0088fb45e8efeb2d8de6912a9c3533da918376a24ca5f84144680f |
  | sec_2014q2 | sec_fsds_2014q2.zip | ab03600231a08369a980a31dde8bb78b6cd49f56d39ab7b90ca5bc0cfd52aa7f |
  | sec_2014q3 | sec_fsds_2014q3.zip | 4d10510a2f17a6da8012d83f66bed7fbb434bca2529f7b2a92043c522d2c52b1 |
  | sec_2014q4 | sec_fsds_2014q4.zip | c82395b7df380a95b30d652784372a5439dea9ed750d89784822bb643cbc4930 |
  | sec_2015q1 | sec_fsds_2015q1.zip | baa9e434480b8299593b781e8156f855e0c4548677329f166f495cbae287e52e |
  | sec_2015q2 | sec_fsds_2015q2.zip | d3cac325930af6ef145d26fb7e035d7933e900ce174a11adaabb33abd87fbfa1 |
  | sec_2015q3 | sec_fsds_2015q3.zip | 9301fa2e346aa6b3a48a36cafab80d1aab5d7970e60bfd168d53ba852a4deca9 |
  | sec_2015q4 | sec_fsds_2015q4.zip | 1723b41ef2a1d3ea6595f6052ef229a80e03cd183391ca9e297a894f9e589d83 |
  | sec_2016q1 | sec_fsds_2016q1.zip | 5c89a6badede1b47ab540913c7484795c7fc4c2a4672ac601b34b8c0afe5a698 |
  | sec_2016q2 | sec_fsds_2016q2.zip | e91daef1f83ab3a6a7a25425f1f09ac6c100be8e42ac7a54e539e1b0c303449c |
  | sec_2016q3 | sec_fsds_2016q3.zip | 4d014b8ee4476887aba067c59bfef967d4b12c905d4b1b3f89e8ff7ff7310156 |
  | sec_2016q4 | sec_fsds_2016q4.zip | b8a9550c386ea95eefcc95fc3b3c19f2b1428c0a7f46d5d547a671c3f9284e26 |
  | sec_2017q1 | sec_fsds_2017q1.zip | ffb6989983c4c9f87e2f39166b20e4a21f024f0fe1adccc199e08da5fc94a915 |
  | sec_2017q2 | sec_fsds_2017q2.zip | 63a590d7deaac8f82d22f08cb2ada46f199341ecc7e7a8a0a7d6a181cec1d53b |
  | sec_2017q3 | sec_fsds_2017q3.zip | 5aa58d799c4fb3f5f98974eb713696d1aebe747a01a794e7ac58517631b5735d |
  | sec_2017q4 | sec_fsds_2017q4.zip | be03bfd71f356a7f53d82a40ee907bb51aec4f61d6ce97f059f2df785bc37658 |
  | sec_2018q1 | sec_fsds_2018q1.zip | f7f0083d28779ff373cd097ded88d5408eae9cc178f89014ca3ed8b24dc84185 |
  | sec_2018q2 | sec_fsds_2018q2.zip | 99daaf8af1fb1ba94b100613536d9dbee5e9a356f0736190963a3a68af623d54 |
  | sec_2018q3 | sec_fsds_2018q3.zip | 30030056223c456d5cb7a42722ffa990345fda12deb5cfff723b1ae47dc9bf8d |
  | sec_2018q4 | sec_fsds_2018q4.zip | ecc103d0979dacdf6cfcc7f0b2273f7b6046c41a3aa7f2e2aacfb8ccd45bc122 |
  | sec_2019q1 | sec_fsds_2019q1.zip | 49f6f0a00b6f1792d22893a3e261f7a329377048eb826079f1a16c7895b76d9d |
  | sec_2019q2 | sec_fsds_2019q2.zip | 765e42efd43687b4ac4ea59c83213857a52dca0a4bd5c490034bd5bea2b6fac3 |
  | sec_2019q3 | sec_fsds_2019q3.zip | 4c57e36f04b54a2b9917537e12974cba68353f765affbf168bd506478780e13e |
  | sec_2019q4 | sec_fsds_2019q4.zip | 1f997c123b6d2fe892eeca0a5f12687e718ab5ae031f148b4a5d82f2689daec3 |
  | sec_2020q1 | sec_fsds_2020q1.zip | 48ed9834c66d565c21130d087eae941b25770e2d7cc8351d17652612289fcd67 |
  | sec_2020q2 | sec_fsds_2020q2.zip | bd796ea10c88e21205da013f9c3f6a20b2b14d3de94f0075e9f529e0ef9a3543 |
  | sec_2020q3 | sec_fsds_2020q3.zip | 6a402070d4b1f12db0d2256533b38705735684ecb58bc12ce53a61dd12abe26e |
  | sec_2020q4 | sec_fsds_2020q4.zip | 7cabec2c9b90511983623e6db3869b24c7a894466bd409f060a8da32790ae68e |
  | sec_2021q1 | sec_fsds_2021q1.zip | 6a776a9fa3d974476101efa9a4bfc531b7cdc2763abd45a6f70dd240a223843b |
  | sec_2021q2 | sec_fsds_2021q2.zip | 528b91432896eba74661c20481edb327809f3a0bf00e01d81821fe8e6078bc33 |
  | sec_2021q3 | sec_fsds_2021q3.zip | 0fae2ceb149c0fe7e83b35b19157f910c864dee7e25d5ecf8b93dc42ee261b99 |
  | sec_2021q4 | sec_fsds_2021q4.zip | 30d21449c0488e71dfb88ba8f85644a0e72194864e95111b3c1c120b3514c594 |
  | sec_2022q1 | sec_fsds_2022q1.zip | 2ebeef77727a383f878bc28ff22498fd292a8dbab04216877b4b130ca00c1520 |
  | sec_2022q2 | sec_fsds_2022q2.zip | 8939a4cafeabf7c94bde48be0e8c444f6332e4a9663698a89242eddd1036d27e |
  | sec_2022q3 | sec_fsds_2022q3.zip | 4bbfdc953177acf1a430a9f0a624dd8244bc81292d42872107d0446d06167c26 |
  | sec_2022q4 | sec_fsds_2022q4.zip | 83bdc7a9545479eb64d118688c888ba8e7554ebc774f3ab8a8b0cc1decb87f28 |
  | sec_2023q1 | sec_fsds_2023q1.zip | 479638c1be4088fa2ae42d2947468913eaff5ad0f093c412ba4340af8a8f791e |
  | sec_2023q2 | sec_fsds_2023q2.zip | f028f1e8d24313e7619aa87c7c683a459452e7e81a8e5ba72d7ce39ddf62bda9 |
  | sec_2023q3 | sec_fsds_2023q3.zip | f075d721dde4393dabd49c1746578294ada4665ec29c85c2b3184f44f6f09187 |
  | sec_2023q4 | sec_fsds_2023q4.zip | ad23c5505e59b7305e16bfebb8bb839476689330b85a3e1ce216f809b18d1521 |
  | sec_2024q1 | sec_fsds_2024q1.zip | 94c7894b00903f8ff7186c4250ba1c1daa1bde8b3a0b26fae68f72608b2ffc9b |
  | sec_2024q2 | sec_fsds_2024q2.zip | 698796e9f0946501d3dc74e7696a6c8c71cf32b66026e053722a784236b37761 |
  | sec_2024q3 | sec_fsds_2024q3.zip | b1823f2d65189f0d5ecbb1968d683c59df762129ae1b23bda0394093a69e0da9 |
  | sec_2024q4 | sec_fsds_2024q4.zip | 9a2cbbaf39c94aa642b33d512f4def92b198d3bfd12d2267bcd27abe55b9902d |
  | sec_2025q1 | sec_fsds_2025q1.zip | 4386e7057cc216b6fc729d8f957998acb831d29be7b16f6d8ed0f6b1ab74eba5 |
  | sec_2025q2 | sec_fsds_2025q2.zip | 81bf19bdb5606d5ee0164a8de8b7e96d5546170e42e59bcbf95b652ca83ac5d7 |
  | sec_2025q3 | sec_fsds_2025q3.zip | ebe25fa74c3655f4738ed9eb144af3953c3981c80f57d74829fb9ad68b114710 |
  | sec_2025q4 | sec_fsds_2025q4.zip | 2b36ac3850c022cf19edd882e31c3c453c7666677b9fdd2e1f7748fdb5768c6e |
- [ ] **Step 5: Add the bib entries.**
  - `daepp2015`: `@article`, with title, authors, journal, volume, year and DOI exactly as Crossref returns them for 10.1098/rsif.2015.0120.
  - `sec2025fsds`: `@misc`, U.S. Securities and Exchange Commission, Financial Statement Data Sets, `url = {https://www.sec.gov/data-research/sec-markets-data/financial-statement-data-sets}`, `urldate = {2026-12-18}`.
- [ ] **Step 6: Run `make test && make data`.** Expected: PASS. The 13 old rows and the 56 SEC rows each print `OK` or `OK (cached)`. A second `make data` prints only `OK (cached)` and runs no download.
- [ ] **Step 7: Commit** (after Jens's go): `git commit -m "SEC data sources and references"`

### Task 4: Companies report (de + en)

**Files:**
- Create: `analysis/R/companies.R`, `analysis/companies.qmd`, `analysis/en/companies.qmd`
- Modify: `tests/reports.rs` and `Makefile` (`REPORTS` gets `companies`)

**Interfaces:**
- Consumes:
  - `data/firms/*.csv` (Task 2);
  - `data/raw/sec_fsds_*.zip` (Task 3).

  Each zip holds tab-separated `sub.txt` and `num.txt`. Read them with `readr::read_tsv(unz(zip, "sub.txt"), quote = "")`, because company names contain quotes. Each `num.txt` is about 500 MB. Keep only:
  - rows whose `adsh` is a `10-K` in `sub.txt`;
  - the tags `Revenues`, `RevenueFromContractWithCustomerExcludingAssessedTax`, `SalesRevenueNet`, `Assets`, `NetIncomeLoss`, `OperatingIncomeLoss`, `CostsAndExpenses` and `StockholdersEquity`;
  - `uom == "USD"`, empty `coreg` and empty `segments` (the column is missing in older quarters);
  - `ddate == period`, with `qtrs == 0` for Assets and Equity and `qtrs == 4` for everything else.

  Cache the reduced tables in `data/derived/sec.rds`, together with the 56 sha256 values from `sources.tsv`. Rebuild it when the values differ. Revenue is the largest of the three revenue tags.

- [ ] **Step 1: Add `companies` to `REPORTS`** in the test, then run `make test`. Expected: FAIL.
- [ ] **Step 2: Write `analysis/R/companies.R`** with these chunks:
  - `setup`: read the three firm CSVs, then load or build `sec.rds`.
  - `model`:
    - **Hazard.** Hazard by age bin from the firm CSVs (bins 0–10, 10–25, 25–50, 50–75, 75–100, 100–150), with binomial 95 % CIs.
    - **Plot.** Plot it for all three runs on a log axis.
    - **Guards.** For the b = 0.75 runs, the 75–150 hazard is > 0 and its ratio to 10–25 is > 0.3. For b = 1, that ratio is < 0.25.
  - `scaling`:
    - **Years.** Use two fiscal years, computed from the data and never typed: the earliest and the latest year with ≥ 3000 firms that have revenue > $1 M.
    - **Filings.** One filing per CIK and fiscal year: the latest `10-K`.
    - **Fits.** For each variable, fit OLS of log10 y on log10 revenue, with CI and R².
    - **Robustness.** Add a sensitivity fit with SIC-division fixed effects (first digit of `sic`).
    - **Drops.** Count non-positive values per variable, and compute the loss share.
    - **Guards.** Assets lie below 1 in both years (upper CI < 1). Equity lies below 1. Operating income's CI covers 1 in at least one year.
  - `survival`:
    - **Lives.** Use 10-K filing years per CIK. The last complete year L is the latest year with filings in all four quarters. A firm is dead if its last year < L; otherwise it is censored.
    - **Cohorts.** Take cohorts entering after the first data year, which avoids left truncation. Show Kaplan–Meier (`survival::survfit`) with CI and the hazard per year of age with binomial CIs.
    - **Age effect.** Fit a logistic regression of death on age for age ≥ 3 and report the slope with its CI.
    - **Half-life.** ln 2 ÷ h for ages ≥ 3, with a CI from h's CI. Compare it with Daepp's ~10 years.
    - **Incumbents.** For firms already filing in the first year, compute the calendar-year hazard.
    - **Guards.** Every age from 3 up has a hazard > 0.05. The prose states the age slope exactly as its CI reads: falling, flat or rising. Its guard checks the sign of the CI bounds, nothing tighter.
  - `criticism`: no `stopifnot`, only counts quoted in the prose:
    - the share of deaths that are the CIK's last 10-K filed in the year before L;
    - the number of CIKs with gaps.
- [ ] **Step 3: Write the German and English prose.** Sections:
  - `{#model}`: the growth equation with noise. The plateau with b < 1 gives constant mortality, and b = 1 lets firms escape. Warn that the model builds this in.
  - `{#data}`: FSDS, why 2012, no employee counts, revenue as size, the loss share;
  - `{#scaling}`;
  - `{#mortality}`: KM, hazard by age, half-life, daepp2015;
  - `{#limits}`: death = stopped filing (mergers, going private, deregistration), left truncation, right censoring, survivors only in the log fits;
  - `{#findings}`.

  Every number comes from inline R, and every typed claim has a guard in `companies.R`.
- [ ] **Step 4: Run `make test && make report`.** Expected: PASS. All 8 reports render without warnings.
- [ ] **Step 5: Check by hand.** Each exponent appears with its CI. The report never says "bankrupt" or "per employee", or their German forms "Pleite", "Konkurs" and "pro Kopf"/"pro Mitarbeiter", for the SEC data.
- [ ] **Step 6: Commit** (after Jens's go): `git commit -m "Companies report: firm mortality model against SEC filings"`

### Task 5: README and CLAUDE.md

**Files:**
- Modify: `README.md`, `CLAUDE.md`

- [ ] **Step 1: Update `README.md`.**
  - Status: Plan 3 is done.
  - Path table: add `src/firm.rs` and the companies report.
  - Data table: add the SEC rows as one line, plus the 5.5 GB size and the cache.
- [ ] **Step 2: Update `CLAUDE.md` Quirks.**
  - **SEC contact.** SEC answers 403 without a contact User-Agent. It lives in `~/.secrets/sec.env` as `SEC_USER_AGENT`, and Jens writes that file himself, because hooks block agents from writing to `~/.secrets`.
  - **Rejected sources.** `companyfacts.zip` and the EDGAR full index are regenerated, so their hashes drift. Only FSDS quarter zips are pinned.
  - **Not built yet.** The "Not built yet" line now names only the web app (plan 4).
- [ ] **Step 3: Run `make test`.** Expected: PASS.
- [ ] **Step 4: Commit** (after Jens's go): `git commit -m "README and CLAUDE.md for plan 3"`

---

## Afterwards

- **Plan 4 – Web app:** the vol-1 look, wasm, tour. Domain and site repo need Jens's go.
