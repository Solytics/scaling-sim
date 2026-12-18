# Code for companies.qmd and en/companies.qmd; each `## ---- label` is one chunk.

## ---- setup
library(tidyverse)
library(survival)

blue <- "#257de0"    # data, b = 0.75 runs
orange <- "#f47230"  # theory, b = 1 run
grey <- "#8a8a8a"    # reference lines
theme_set(theme_minimal(base_size = 13) +
  theme(panel.grid.minor = element_blank(), legend.position = "top"))

# Simulated firms from `make sim`: one row per firm, age = death time or t_max if censored.
firms <- list.files(here::here("data/firms"), "\\.csv$", full.names = TRUE) |>
  map(read_csv, show_col_types = FALSE) |>
  list_rbind()
t_max <- max(firms$age)  # censoring age of the runs

# SEC Financial Statement Data Sets (sec2025fsds): one zip per quarter with sub.txt (filings) and
# num.txt (values). Reducing the 56 quarters takes minutes, so the result is cached in sec.rds,
# keyed on the sha256 values in sources.tsv and on `cache_version`; a change in either rebuilds it.
sec_tags <- c(rev1 = "Revenues", rev2 = "RevenueFromContractWithCustomerExcludingAssessedTax",
              rev3 = "SalesRevenueNet", assets = "Assets", net_income = "NetIncomeLoss",
              op_income = "OperatingIncomeLoss", costs = "CostsAndExpenses", equity = "StockholdersEquity")
stocks <- c("Assets", "StockholdersEquity")  # balance-sheet values: qtrs 0; all others are flows over 4 quarters
sec_src <- read_tsv(here::here("analysis/sources.tsv"), col_types = cols(.default = "c")) |>
  filter(str_starts(id, "sec_"))
stopifnot(nrow(sec_src) == 56)
cache <- here::here("data/derived/sec.rds")
cache_version <- "2"  # bump when read_quarter changes

# One quarter: every 10-K filing, its values for the tags above at the fiscal-year end, and the
# number of 10-Ks that tag an employee count at all.
# quote = "" because company names contain quotes. Rows whose quoted segments hold a tab split
# into too many columns; they all have segments, so the filter drops them. Empty values are XBRL nil.
read_quarter <- \(zip) {
  sub <- read_tsv(unz(zip, "sub.txt"), quote = "", col_types = cols(.default = "c"), progress = FALSE) |>
    filter(form == "10-K") |>
    select(adsh, cik, name, sic, period, fy, filed)
  num <- suppressWarnings(read_tsv(unz(zip, "num.txt"), quote = "", col_types = cols(.default = "c"),
                                   col_select = any_of(c("adsh", "tag", "ddate", "qtrs", "uom", "segments",
                                                         "coreg", "value")), progress = FALSE))
  if (!"segments" %in% names(num)) num$segments <- NA_character_  # older quarters lack the column
  employees <- n_distinct(num$adsh[num$adsh %in% sub$adsh & str_detect(num$tag, "NumberOfEmployees")])
  num <- num |>
    filter(adsh %in% sub$adsh, tag %in% sec_tags, uom == "USD", is.na(coreg), is.na(segments), !is.na(value),
           qtrs == if_else(tag %in% stocks, "0", "4")) |>
    inner_join(select(sub, adsh, period), by = "adsh") |>
    filter(ddate == period) |>
    transmute(adsh, tag, value = as.numeric(value))
  stopifnot(!anyNA(num$value))
  list(sub = sub, num = num, employees = employees)
}
sec <- if (file.exists(cache)) readRDS(cache) else NULL
key <- c(cache_version, sec_src$sha256)
if (!identical(sec$key, key)) {
  parts <- map(here::here("data/raw", sec_src$file), read_quarter)
  sec <- list(key = key, employees = sum(map_int(parts, "employees")),
              sub = map(parts, "sub") |> list_rbind(),
              num = map(parts, "num") |> list_rbind())
  dir.create(dirname(cache), showWarnings = FALSE)
  saveRDS(sec, cache)
}

## ---- model
# Repeats the `make sim` parameters (Makefile): change both together. m0 and the floor are the
# CLI defaults; the CSVs carry only b and σ.
params <- tibble(b = c(0.75, 0.75, 1), sigma = c(0.12, 0.16, 0.25), a = c(0.1, 0.1, 0.15), c = 0.1)
m0 <- 0.5
floor_m <- 0.25
run_dead <- firms |> summarise(n = n(), dead = mean(dead), .by = c(b, sigma))
stopifnot(identical(paste(run_dead$b, run_dead$sigma), paste(params$b, params$sigma)))  # same runs, same order
# Plateau m* = (a/c)^(1/(1−b)) for b < 1; for b = 1 the drift of ln m is a − c − σ²/2.
p75 <- filter(params, b < 1)
m_star <- unique((p75$a / p75$c)^(1 / (1 - p75$b)))
p1 <- filter(params, b == 1)
drift1 <- p1$a - p1$c - p1$sigma^2 / 2
stopifnot(length(m_star) == 1, m_star > m0, drift1 > 0)

# Hazard by age bin: deaths in the bin ÷ firms alive at its start ÷ bin width, with a binomial 95 % CI.
hazard_bins <- \(d, edges) tibble(lo = head(edges, -1), hi = tail(edges, -1)) |>
  mutate(at_risk = map_int(lo, \(l) sum(d$age >= l)),
         deaths = map2_int(lo, hi, \(l, h) sum(d$dead == 1 & d$age >= l & d$age < h)),
         ci = map2(deaths, at_risk, \(k, n) binom.test(k, n)$conf.int),
         width = hi - lo,
         hazard = deaths / at_risk / width,
         h_lo = map_dbl(ci, 1) / width, h_hi = map_dbl(ci, 2) / width) |>
  select(-ci)
runs <- firms |> nest(.by = c(b, sigma))
model_bins <- runs |>
  mutate(h = map(data, \(d) hazard_bins(d, c(0, 10, 25, 50, 75, 100, t_max)))) |>
  select(-data) |>
  unnest(h)
# The late plateau (75 to the end) against the early 10–25 bin, per run.
early_bin <- c(10, 25)
late_from <- 75
late_ratio <- runs |>
  mutate(h = map(data, \(d) hazard_bins(d, c(early_bin, late_from, t_max)))) |>
  select(-data) |>
  unnest(h) |>
  summarise(late = hazard[lo == late_from], ratio = hazard[lo == late_from] / hazard[lo == early_bin[1]],
            .by = c(b, sigma))
lr <- \(i) late_ratio[late_ratio$b == params$b[i] & late_ratio$sigma == params$sigma[i], ]  # run i of params
plateau <- filter(late_ratio, b < 1)
escape <- filter(late_ratio, b == 1)
# The prose states these in words: with b < 1 mortality stays, with b = 1 firms escape.
stopifnot(
  nrow(plateau) == 2, nrow(escape) == 1,
  all(plateau$late > 0), all(plateau$ratio > 0.3),
  escape$ratio < 0.25
)

## ---- model-plot
run_label <- \(b, sigma) paste0("b = ", fmt(b), ", σ = ", fmt(sigma))
model_bins |>
  mutate(run = run_label(b, sigma), mid = (lo + hi) / 2) |>
  ggplot(aes(mid, hazard, colour = run)) +
  geom_errorbar(aes(ymin = h_lo, ymax = h_hi), width = 3) +
  geom_line() +
  geom_point(size = 2) +
  scale_y_log10() +
  scale_colour_manual(NULL, values = c(blue, "#0b3d7a", orange)) +
  labs(x = tr("Alter (Modellzeit)", "Age (model time)"),
       y = tr("Sterberate je Zeiteinheit (log)", "Hazard per unit time (log)"))

## ---- scaling
sic_division <- \(sic) substr(sic, 1, 1)
# One filing per CIK and fiscal year: the latest 10-K.
filings <- sec$sub |>
  mutate(fy = as.integer(fy)) |>
  filter(!is.na(fy)) |>
  arrange(desc(filed), desc(adsh)) |>
  distinct(cik, fy, .keep_all = TRUE)
values <- sec$num |>
  mutate(var = names(sec_tags)[match(tag, sec_tags)]) |>
  select(-tag) |>
  pivot_wider(names_from = var, values_from = value)
fy_data <- inner_join(filings, values, by = "adsh") |>
  mutate(revenue = pmax(rev1, rev2, rev3, na.rm = TRUE)) |>
  filter(revenue > 1e6)
stopifnot(!anyDuplicated(select(fy_data, cik, fy)))
# The two years: earliest and latest fiscal year from the first data year y0 on with at least 3000
# firms above $1 M revenue. Fiscal years before y0 hold only the reports filed late, from y0 on.
y0 <- min(year(ymd(sec$sub$filed)))
min_firms <- 3000
fy_counts <- count(fy_data, fy)
sec_years <- range(fy_counts$fy[fy_counts$n >= min_firms & fy_counts$fy >= y0])
fy_data <- filter(fy_data, fy %in% sec_years)

y_vars <- c("assets", "net_income", "op_income", "costs", "equity")
y_label <- c(assets = tr("Bilanzsumme", "Assets"), net_income = tr("Jahresüberschuss", "Net income"),
             op_income = tr("Betriebsergebnis", "Operating income"),
             costs = tr("Kosten und Aufwendungen", "Costs and expenses"),
             equity = tr("Eigenkapital", "Stockholders' equity"))
long <- fy_data |>
  select(cik, fy, sic, revenue, all_of(y_vars)) |>
  pivot_longer(all_of(y_vars), names_to = "var", values_to = "y") |>
  filter(!is.na(y))
# Non-positive values have no logarithm: counted per variable and year, then dropped.
drops <- long |>
  summarise(reported = n(), nonpositive = sum(y <= 0), kept = sum(y > 0), .by = c(var, fy)) |>
  arrange(match(var, y_vars), fy)
loss_share <- fy_data |>
  filter(!is.na(net_income)) |>
  summarise(share = mean(net_income < 0), .by = fy) |>
  arrange(fy)

# OLS of log10 y on log10 revenue: slope with its 95 % CI and R². Extra terms go into `rhs`.
fit <- \(d, rhs = "") {
  m <- lm(as.formula(paste("log10(y) ~ log10(revenue)", rhs)), d)
  ci <- confint(m)["log10(revenue)", ]
  r <- tibble(n = nrow(d), slope = coef(m)[["log10(revenue)"]], lo = ci[[1]], hi = ci[[2]],
              r2 = summary(m)$r.squared)
  stopifnot(all(is.finite(c(r$slope, r$lo, r$hi, r$r2))))
  r
}
positive <- filter(long, y > 0)
fits <- positive |>
  nest(.by = c(var, fy)) |>
  mutate(f = map(data, fit), fe = map(data, \(d) fit(filter(d, !is.na(sic)), "+ sic_division(sic)"))) |>
  select(-data) |>
  unnest(f) |>
  unnest(fe, names_sep = "_") |>
  arrange(match(var, y_vars), fy)
ft <- \(v, y) fits[fits$var == v & fits$fy == y, ]
fe <- \(v, y) ft(v, y) |> transmute(slope = fe_slope, lo = fe_lo, hi = fe_hi)

sfmt <- \(x, d) sub("^-", "−", fmt(x, d))  # typographic minus
# "0.95 (95 % CI 0.94 to 0.97)" in the report's language
est <- \(x, d = 2) paste0(sfmt(x$slope, d), " (", tr("95-%-KI ", "95 % CI "),
                          sfmt(x$lo, d), " ", tr("bis", "to"), " ", sfmt(x$hi, d), ")")
covers <- \(x, k) x$lo <= k & k <= x$hi
# Where the CI lies against 1. The firm model predicts no revenue exponents, so 1 is the only yardstick.
verdict <- \(x) if (covers(x, 1)) tr("enthält 1", "contains 1") else
  if (x$hi < 1) tr("unter 1", "below 1") else tr("über 1", "above 1")

# The reverse fit (log revenue on log y) implies the exponent slope / R²: "below 1" depends on direction.
reverse <- \(v) ft(v, sec_years)$slope / ft(v, sec_years)$r2
stopifnot(
  all(reverse("assets") > 1),                       # reversed, assets lie above 1 in both years
  all(ft("assets", sec_years)$hi < 1),              # assets grow more slowly than revenue, both years
  all(ft("equity", sec_years)$hi < 1),              # so does equity
  any(covers(ft("op_income", sec_years), 1)),      # operating income: linear in at least one year
  max(abs(fits$fe_slope - fits$slope)) < 0.05,      # SIC divisions move no exponent much
  sec$employees / nrow(sec$sub) < 0.01              # employee counts: almost never tagged
)

## ---- survival
# Lives from 10-K filing years. L, the last complete year, is the latest year with 10-Ks filed in
# all four quarters. A firm whose last 10-K falls before L is dead (stopped filing); otherwise censored.
filed_10k <- sec$sub |>
  transmute(cik, date = ymd(filed), year = year(date), quarter = quarter(date))
L <- filed_10k |> distinct(year, quarter) |> count(year) |> filter(n == 4) |> pull(year) |> max()
lives <- filed_10k |>
  filter(year <= L) |>
  summarise(first = min(year), last = max(year), years = n_distinct(year), .by = cik) |>
  mutate(dead = last < L)
# SIC of a firm's first 10-K; 6770 = blank checks (shell companies, SPACs).
first_sic <- sec$sub |> arrange(filed) |> distinct(cik, .keep_all = TRUE) |> select(cik, sic)
# Cohorts entering after the first data year have a known birth; the last year adds no risk-year.
cohorts <- filter(lives, first > y0, first < L) |>
  left_join(first_sic, by = "cik") |>
  mutate(shell = sic %in% "6770")
# One row per firm and year of age at risk: dead firms up to their death age, censored ones up to L − 1.
person_years <- cohorts |>
  mutate(top = if_else(dead, last - first, L - 1 - first)) |>
  uncount(top + 1, .id = "age") |>
  mutate(age = age - 1L, died = dead & age == last - first, year = first + age)
binom_ci <- \(k, n, i) map2_dbl(k, n, \(k, n) binom.test(k, n)$conf.int[[i]])
hazard_by_age <- \(py) py |>
  summarise(at_risk = n(), deaths = sum(died), .by = age) |>
  arrange(age) |>
  mutate(hazard = deaths / at_risk, lo = binom_ci(deaths, at_risk, 1), hi = binom_ci(deaths, at_risk, 2))
age_hazard <- hazard_by_age(person_years)
age_hazard_no_shell <- hazard_by_age(filter(person_years, !shell))
shell_share <- mean(cohorts$shell)
young <- 0:2  # ages whose hazard the prose quotes with and without shells
young_h <- \(h) h$hazard[match(young, h$age)]
and_list <- \(x) paste(paste(head(x, -1), collapse = ", "), tr("und", "and"), tail(x, 1))
# Kaplan–Meier: death in the year after the last filing; censored firms are known alive up to L − first.
km <- survfit(Surv(if_else(dead, last - first + 1, L - first), dead) ~ 1, data = cohorts)

km_median <- unname(summary(km)$table[["median"]])  # years until half the cohort stopped filing

# From age 3 on: does the hazard change with age? Logistic regression on the person-years.
min_age <- 3
min_hazard <- 0.05
older <- filter(person_years, age >= min_age)
age_glm <- glm(died ~ age, binomial, older)
age_fit <- tibble(slope = coef(age_glm)[["age"]], lo = confint.default(age_glm)["age", 1],
                  hi = confint.default(age_glm)["age", 2])
# Pooled yearly hazard h from age 3 on; half-life = ln 2 ÷ −ln(1 − h), the CI of h transformed.
h_old <- tibble(deaths = sum(older$died), at_risk = nrow(older), h = deaths / at_risk,
                lo = binom_ci(deaths, at_risk, 1), hi = binom_ci(deaths, at_risk, 2))
half_life_of <- \(h) log(2) / -log(1 - h)
half_life <- tibble(slope = half_life_of(h_old$h), lo = half_life_of(h_old$hi), hi = half_life_of(h_old$lo))
daepp_half_life <- 10  # years, Compustat 1950–2009 (daepp2015)

# Incumbents: firms already filing in the first year; their hazard per calendar year.
incumbents <- filter(lives, first == y0)
calendar <- tibble(year = y0:(L - 1)) |>
  mutate(at_risk = map_int(year, \(y) sum(incumbents$last >= y)),
         deaths = map_int(year, \(y) sum(incumbents$last == y)),
         hazard = deaths / at_risk, lo = binom_ci(deaths, at_risk, 1), hi = binom_ci(deaths, at_risk, 2))
# Trend of the incumbents' hazard over calendar years: logistic slope per year with its CI.
calendar_glm <- glm(cbind(deaths, at_risk - deaths) ~ year, binomial, calendar)
calendar_fit <- tibble(slope = coef(calendar_glm)[["year"]], lo = confint.default(calendar_glm)["year", 1],
                       hi = confint.default(calendar_glm)["year", 2])
early <- filter(calendar, year <= y0 + 4)
late <- filter(calendar, year >= L - 5)
# Same calendar window: entrants from age 3 on against incumbents, who have filed since y0 at least.
pooled <- \(deaths, at_risk) tibble(deaths, at_risk, h = deaths / at_risk,
                                    lo = binom_ci(deaths, at_risk, 1), hi = binom_ci(deaths, at_risk, 2))
window_entrants <- filter(older, year %in% late$year)
h_entrants <- pooled(sum(window_entrants$died), nrow(window_entrants))
h_incumbents <- pooled(sum(late$deaths), sum(late$at_risk))
contrast <- prop.test(c(h_entrants$deaths, h_incumbents$deaths), c(h_entrants$at_risk, h_incumbents$at_risk))

# The prose states these in words; a data change must fail the render, not print a false sentence.
stopifnot(
  all(is.finite(c(age_fit$slope, age_fit$lo, age_fit$hi, half_life$lo, half_life$hi))),
  all(age_hazard$hazard[age_hazard$age >= min_age] > min_hazard),  # every age from 3 up: far from 0
  age_fit$lo < 0, age_fit$hi > 0,                             # age slope: flat, its CI holds 0
  half_life$hi < daepp_half_life,                             # shorter than Daepp's ~10 years
  calendar_fit$hi < 0,                                        # incumbents' hazard falls over the years
  contrast$conf.int[[1]] > 0                                  # same years: entrants stop more often
)

## ---- criticism
# No guards here, only counts the prose quotes.
deaths <- filter(lives, dead)
edge_share <- mean(deaths$last == L - 1)  # deaths that are a last 10-K in the year before L
gap_ciks <- sum(lives$years < lives$last - lives$first + 1)  # CIKs with a year without 10-K in between

## ---- exponents
bind_rows(
  fits |> transmute(var, fy, slope, lo, hi, kind = tr("OLS", "OLS")),
  fits |> transmute(var, fy, slope = fe_slope, lo = fe_lo, hi = fe_hi,
                    kind = tr("mit SIC-Sparten", "with SIC divisions"))
) |>
  mutate(row = fct_rev(factor(y_label[var], y_label)), fy = factor(fy)) |>
  ggplot(aes(slope, row, colour = fy, shape = kind)) +
  geom_vline(xintercept = 1, colour = grey, linetype = "dotted") +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.3, orientation = "y",
                position = position_dodge(width = 0.7)) +
  geom_point(size = 2, position = position_dodge(width = 0.7)) +
  scale_colour_manual(tr("Geschäftsjahr", "Fiscal year"), values = c(blue, "black")) +
  scale_shape_manual(NULL, values = c(16, 4)) +
  guides(colour = guide_legend(nrow = 1), shape = guide_legend(nrow = 1)) +
  theme(legend.box = "vertical") +
  labs(x = tr("Exponent gegen den Umsatz, 95-%-KI", "Exponent against revenue, 95 % CI"), y = NULL)

## ---- exponent-table
fits |>
  transmute(y = y_label[var], fy, n = num(n), est = est(fits), r2 = fmt(r2),
            verdict = map_chr(seq_len(n()), \(i) verdict(fits[i, ])),
            fe = est(tibble(slope = fe_slope, lo = fe_lo, hi = fe_hi))) |>
  knitr::kable(col.names = c(tr("Größe", "Quantity"), tr("GJ", "FY"), "n", tr("β (95-%-KI)", "β (95 % CI)"),
                             "R²", tr("Intervall", "Interval"), tr("β mit SIC-Sparten", "β with SIC divisions")),
               align = "llrrrlr")

## ---- drops
drops |>
  transmute(y = y_label[var], fy, reported = num(reported), nonpositive = num(nonpositive), kept = num(kept)) |>
  knitr::kable(col.names = c(tr("Größe", "Quantity"), tr("GJ", "FY"), tr("gemeldet", "Reported"),
                             "≤ 0", tr("genutzt", "Kept")), align = "llrrr")

## ---- km
km_df <- tibble(age = km$time, surv = km$surv, lo = km$lower, hi = km$upper) |>
  add_row(age = 0, surv = 1, lo = 1, hi = 1, .before = 1)
ggplot(km_df, aes(age, surv)) +
  geom_step(aes(y = lo), colour = blue, linetype = "dashed", linewidth = 0.3) +
  geom_step(aes(y = hi), colour = blue, linetype = "dashed", linewidth = 0.3) +
  geom_step(colour = blue) +
  scale_x_continuous(breaks = scales::breaks_width(2)) +
  geom_hline(yintercept = 0.5, colour = grey, linetype = "dotted") +
  scale_y_continuous(labels = \(x) pct(x), limits = c(0, 1)) +
  labs(x = tr("Jahre seit dem ersten 10-K", "Years since the first 10-K"),
       y = tr("Anteil, der noch 10-Ks einreicht", "Share still filing 10-Ks"))

## ---- hazard
bind_rows(
  age_hazard |> transmute(x = age, hazard, lo, hi, panel = tr("Neue Firmen: nach Alter", "New firms: by age")),
  calendar |> transmute(x = year, hazard, lo, hi,
                        panel = paste0(tr("Firmen von ", "Firms of "), y0, tr(": nach Kalenderjahr", ": by calendar year")))
) |>
  mutate(panel = fct_inorder(panel)) |>
  ggplot(aes(x, hazard)) +
  geom_errorbar(aes(ymin = lo, ymax = hi), width = 0.3, colour = blue) +
  geom_point(colour = blue, size = 2) +
  facet_wrap(~panel, scales = "free_x") +
  scale_x_continuous(breaks = scales::breaks_pretty()) +
  scale_y_continuous(labels = \(x) pct(x), limits = c(0, NA)) +
  labs(x = tr("Alter in Jahren | Kalenderjahr", "Age in years | calendar year"),
       y = tr("Anteil, der aufhört (95-%-KI)", "Share that stops (95 % CI)"))
