# Code for cities.qmd and en/cities.qmd; each `## ---- label` is one chunk.

## ---- setup
library(tidyverse)
library(jsonlite)
library(readxl)

blue <- "#257de0"    # data, fits
orange <- "#f47230"  # theory: 7/6 and 5/6
grey <- "#8a8a8a"    # 1, linear
theme_set(theme_minimal(base_size = 13) +
  theme(panel.grid.minor = element_blank(), legend.position = "top"))

raw <- \(f) here::here("data/raw", f)
# Log axes with round breaks, labelled 100K, 1M, 10B.
log_breaks <- list(breaks = scales::breaks_log(6), labels = scales::label_number(scale_cut = scales::cut_short_scale()))
log_x <- do.call(scale_x_log10, log_breaks)
log_y <- do.call(scale_y_log10, log_breaks)

# OECD FUA database via DBnomics (oecd2025fua): one doc per FUA, years and values as lists.
# Id = text before the first "."; name = text before " – Annual – ", without a trailing "(id)".
dbnomics <- \(f) {
  d <- fromJSON(raw(f))$series$docs
  id <- sub("\\..*", "", d$series_code)
  tibble(id, name = str_remove(sub(" – Annual – .*", "", d$series_name), paste0(" \\(", id, "\\)$")),
         year = d$period, value = map(d$value, as.character)) |>
    unnest(c(year, value)) |>
    mutate(year = as.integer(year), country = sub("[0-9].*", "", id))
}
oecd_gdp <- dbnomics("oecd_fua_gdp.json")        # million USD, PPP
oecd_gdppc <- dbnomics("oecd_fua_gdppc.json")    # USD per head, PPP
oecd_patents <- dbnomics("oecd_fua_patents.json")  # patent applications, all technologies
oecd_area <- bind_rows(dbnomics("oecd_fua_area1.json"), dbnomics("oecd_fua_area2.json"))  # built-up km²

# VGRdL (vgrdl2025): sheet 1.1 GDP in million EUR, sheet 5 inhabitants in thousands.
# Kreise are the rows whose Regionalschlüssel has five characters, plus the city-states Hamburg (02)
# and Berlin (11): each is a Land and a Kreis at once, so it carries the Land's two-character key.
vgrdl <- \(sheet) read_excel(raw("vgrdl_r2b1_bs2025_4.xlsx"), sheet, skip = 4, col_types = "text") |>
  rename(ags = 3, name = Gebietseinheit) |>
  filter(nchar(ags) == 5 | ags %in% c("02", "11")) |>
  pivot_longer(matches("^[0-9]{4}$"), names_to = "year", values_to = "value") |>
  select(ags, name, year, value)
kreis_gdp <- vgrdl("1.1")
kreis_pop <- vgrdl("5")

# US metros 2013 and road miles, from the data of leitao2016.
us_gdp_raw <- read_tsv(raw("USmetro_gdp_pop_2013.tsv"), col_types = "ccc")
us_roads_raw <- read_csv(raw("metropolitan-miles.csv"), col_names = c("name", "population", "miles"),
                         col_types = "ccc")

# Shalizi's BEA files (shalizi2011): "#" marks comments; GDP in million chained 2001 dollars.
shalizi_pop <- read_csv(raw("shalizi-population-2006.csv"), comment = "#", col_types = cols(.default = "c"))
shalizi_gdp <- read_csv(raw("shalizi-real-gdp-2006.csv"), comment = "#", col_types = cols(.default = "c"))

# Simulated cities from `make sim` (Task 2).
sim <- list.files(here::here("data/cities"), "^alpha.*\\.csv$", full.names = TRUE) |>
  map(read_csv, show_col_types = FALSE) |>
  list_rbind()

## ---- clean
# Markers for missing values become NA; anything else that is not a number stops the render.
to_num <- \(x) {
  x <- str_trim(str_remove_all(x, ","))
  x[x %in% c("NA", "(D)", "–", "-", ".", "")] <- NA
  v <- suppressWarnings(as.numeric(x))
  stopifnot(identical(is.na(v), is.na(x)))
  v
}
# Rows usable for log(): both values present and positive.
usable <- \(d) is.finite(d$x) & is.finite(d$y) & d$x > 0 & d$y > 0  # Inf (e.g. x / 0) is dropped too
tally <- \(d, source, year) tibble(
  source, year, rows = nrow(d),
  no_pop = sum(is.na(d$x)),
  missing = sum(!is.na(d$x) & is.na(d$y)),
  nonpositive = sum(!is.na(d$x) & !is.na(d$y) & (d$x <= 0 | d$y <= 0 | is.infinite(d$x) | is.infinite(d$y))),
  kept = sum(usable(d))
)

# Every id carries one city name across all four OECD files.
names_by_id <- bind_rows(oecd_gdp, oecd_gdppc, oecd_patents, oecd_area) |> distinct(id, name)
stopifnot(!anyDuplicated(names_by_id$id))

# Population = GDP / GDP per head, same id and year.
oecd_pop <- inner_join(
  oecd_gdp |> transmute(id, year, gdp = to_num(value) * 1e6),
  oecd_gdppc |> transmute(id, year, gdppc = to_num(value)),
  by = c("id", "year")
) |> mutate(pop = gdp / gdppc)

# Indicator y against population x; year = the one with the most usable FUAs.
oecd_pair <- \(d, scale = 1) {
  all <- d |>
    transmute(id, name, country, year, y = to_num(value) * scale) |>
    left_join(select(oecd_pop, id, year, x = pop), by = c("id", "year"))
  best <- all |> filter(usable(all)) |> count(year) |> filter(n == max(n)) |> pull(year) |> max()
  filter(all, year == best)
}
oecd <- list(gdp = oecd_pair(oecd_gdp, 1e6), patents = oecd_pair(oecd_patents), area = oecd_pair(oecd_area))
oecd_year <- map_int(oecd, \(d) d$year[1])
# Patents and population share their year: no nearest-year substitution needed.
stopifnot(oecd_year[["patents"]] %in% oecd_pop$year)

# German Kreise: the latest year in which GDP and inhabitants are numbers for every Kreis.
kreise_all <- inner_join(kreis_gdp |> rename(gdp = value), kreis_pop |> select(ags, year, pop = value),
                         by = c("ags", "year")) |>
  mutate(y = to_num(gdp) * 1e6, x = to_num(pop) * 1000, year = as.integer(year))
stopifnot(n_distinct(kreise_all$ags) == 400)  # 294 Landkreise + 106 kreisfreie Städte
kreis_year <- kreise_all |> summarise(ok = all(usable(pick(x, y))), .by = year) |> filter(ok) |> pull(year) |> max()
kreise <- filter(kreise_all, year == kreis_year)
# The same Kreise in the OECD GDP year, so the delineation comparison is not a year comparison.
kreise_fua_year <- filter(kreise_all, year == oecd_year[["gdp"]])

us_year <- 2013L  # both US files: BEA GDP and FHWA road miles, per the leitao2016 data README
us_gdp <- us_gdp_raw |> transmute(name = city, x = to_num(population), y = to_num(gdp_in_million_USD) * 1e6)
us_roads <- us_roads_raw |> transmute(name, x = to_num(population), y = to_num(miles))

shalizi_year <- 2006L
# Full join: metros whose FIPS code differs between the two files stay unmatched and are counted.
shalizi <- full_join(
  shalizi_pop |> transmute(fips = FIPS, name = AreaName, x = to_num(`2006`)),
  shalizi_gdp |> filter(Industry == "All industry total") |> transmute(fips = FIPS, gdp = to_num(`2006`) * 1e6),
  by = "fips"
) |> mutate(y = gdp / x)  # GDP per head
stopifnot(!anyDuplicated(shalizi$fips))

drops <- bind_rows(
  tally(oecd$gdp, tr("OECD: BIP", "OECD: GDP"), oecd_year[["gdp"]]),
  tally(oecd$patents, tr("OECD: Patente", "OECD: patents"), oecd_year[["patents"]]),
  tally(oecd$area, tr("OECD: bebaute Fläche", "OECD: built-up area"), oecd_year[["area"]]),
  tally(kreise, tr("VGRdL: Kreise, BIP", "VGRdL: Kreise, GDP"), kreis_year),
  tally(kreise_fua_year, tr("VGRdL: Kreise, BIP", "VGRdL: Kreise, GDP"), oecd_year[["gdp"]]),
  tally(us_gdp, tr("USA: BIP", "USA: GDP"), us_year),
  tally(us_roads, tr("USA: Straßenmeilen", "USA: road miles"), us_year),
  tally(shalizi, tr("USA: BIP je Kopf (Shalizi)", "USA: GDP per head (Shalizi)"), shalizi_year)
)
oecd <- map(oecd, \(d) filter(d, usable(d)))
kreise <- filter(kreise, usable(kreise))
kreise_fua_year <- filter(kreise_fua_year, usable(kreise_fua_year))
us_gdp <- filter(us_gdp, usable(us_gdp))
us_roads <- filter(us_roads, usable(us_roads))
shalizi <- filter(shalizi, usable(shalizi))
d_row <- \(src) drops[drops$source == src, ]

## ---- fits
# OLS of log y on log x: slope with its 95 % CI. Extra terms (country) go into `rhs`.
fit <- \(d, rhs = "") {
  m <- lm(as.formula(paste("log(y) ~ log(x)", rhs)), d)
  ci <- confint(m)["log(x)", ]
  r <- tibble(n = nrow(d), slope = coef(m)[["log(x)"]], lo = ci[[1]], hi = ci[[2]])
  stopifnot(all(is.finite(c(r$slope, r$lo, r$hi))))
  r
}
sfmt <- \(x, d) sub("^-", "−", fmt(x, d))  # typographic minus
# "1.11 (95 % CI 1.09 to 1.13)" in the report's language
est <- \(x, d = 2) paste0(sfmt(x$slope, d), " (", tr("95-%-KI ", "95 % CI "),
                          sfmt(x$lo, d), " ", tr("bis", "to"), " ", sfmt(x$hi, d), ")")
covers <- \(x, k) x$lo <= k & k <= x$hi
# Which of the model value and 1 the CI contains, as a sentence.
verdict <- \(x, model, label) {
  key <- paste(covers(x, model), covers(x, 1))
  switch(key,
    "TRUE TRUE" = tr(paste0("Das Intervall enthält ", label, " und 1."),
                     paste0("The interval contains both ", label, " and 1.")),
    "TRUE FALSE" = tr(paste0("Das Intervall enthält ", label, ", aber nicht 1."),
                      paste0("The interval contains ", label, " but not 1.")),
    "FALSE TRUE" = tr(paste0("Das Intervall enthält 1, aber nicht ", label, "."),
                      paste0("The interval contains 1 but not ", label, ".")),
    tr(paste0("Das Intervall enthält weder ", label, " noch 1."),
       paste0("The interval contains neither ", label, " nor 1.")))
}

# Simulation: slopes against the exponents the construction builds in.
# Area is n^α exactly, so lm warns of a perfect fit there; that is the point, not a problem.
sim_fits <- sim |>
  pivot_longer(c(area, network, interactions), names_to = "quantity", values_to = "y") |>
  rename(x = n) |>
  nest(.by = c(alpha, quantity)) |>
  mutate(f = map(data, \(d) suppressWarnings(fit(d)))) |>
  unnest(f) |>
  select(-data) |>
  mutate(theory = case_when(quantity == "area" ~ alpha, quantity == "network" ~ (1 + alpha) / 2,
                            quantity == "interactions" ~ (3 - alpha) / 2))
s <- \(a, q) sim_fits[sim_fits$alpha == a & sim_fits$quantity == q, ]
a_23 <- min(sim_fits$alpha)
sim_sizes <- range(sim$n)

# OECD: country fixed effects over all FUAs, and per country where it has ≥ 20 FUAs.
min_fuas <- 20
oecd_fe <- map(oecd, \(d) fit(d, "+ country"))
oecd_countries <- imap(oecd, \(d, ind) d |>
  filter(n() >= min_fuas, .by = country) |>
  nest(.by = country) |>
  mutate(f = map(data, fit), indicator = ind) |>
  unnest(f) |>
  select(-data)) |>
  list_rbind()
oc <- \(ind, cty) oecd_countries[oecd_countries$indicator == ind & oecd_countries$country == cty, ]
n_countries <- map_int(oecd, \(d) n_distinct(d$country))
country_range <- \(ind) range(oecd_countries$slope[oecd_countries$indicator == ind])
country_list <- \(ind) paste(oecd_countries$country[oecd_countries$indicator == ind], collapse = ", ")

us <- list(gdp = fit(us_gdp), roads = fit(us_roads))
kreis_fit <- fit(kreise)
kreis_same <- fit(kreise_fua_year)  # Kreise in the FUA year
# Every year in which all Kreise have values: does the exponent move with the year?
kreis_years <- kreise_all |>
  filter(all(usable(pick(x, y))), .by = year) |>
  nest(.by = year) |>
  mutate(f = map(data, fit)) |>
  unnest(f) |>
  select(-data)
kreis_holds <- sum(covers(kreis_years, 1))  # years whose CI holds 1
fua_de <- oc("gdp", "DE")

# Leitão et al. (2016): y log-normal with E[y] = A x^β and Var[y] = γ E[y]^δ, by maximum likelihood.
leitao_nll <- \(p, x, y, beta = p[["beta"]]) {
  e <- exp(p[["logA"]]) * x^beta
  s2 <- log1p(exp(p[["logg"]]) * e^(p[["delta"]] - 2))
  -sum(dlnorm(y, log(e) - s2 / 2, sqrt(s2), log = TRUE))
}
leitao <- \(d) {
  x <- d$x / exp(mean(log(d$x)))  # centred on the geometric mean for the optimiser
  y <- d$y / exp(mean(log(d$y)))
  ols <- lm(log(y) ~ log(x))
  start <- c(logA = coef(ols)[[1]], beta = coef(ols)[[2]], logg = log(expm1(mean(resid(ols)^2))), delta = 2)
  opt <- \(p, f) optim(optim(p, f)$par, f, method = "BFGS", hessian = TRUE, control = list(maxit = 1000))
  free <- opt(start, \(p) leitao_nll(p, x, y))
  one <- opt(start[-2], \(p) leitao_nll(p, x, y, beta = 1))
  stopifnot(free$convergence == 0, one$convergence == 0,
            free$value <= one$value + 1e-6)  # the free fit nests β = 1, so it cannot fit worse
  se <- sqrt(diag(solve(free$hessian)))
  z <- qnorm(0.975)
  n <- nrow(d)
  r <- tibble(n, ols = coef(ols)[[2]], slope = free$par[["beta"]], lo = slope - z * se[["beta"]],
              hi = slope + z * se[["beta"]], delta = free$par[["delta"]],
              delta_lo = delta - z * se[["delta"]], delta_hi = delta + z * se[["delta"]],
              # BIC(β = 1) − BIC(β free): positive favours β ≠ 1
              dbic = 2 * (one$value - free$value) - log(n))
  stopifnot(all(is.finite(unlist(r))))
  r
}
oecd_us_patents <- filter(oecd$patents, country == "USA")
leitao_fits <- bind_rows(
  leitao(us_gdp) |> mutate(id = "us_gdp", label = paste(tr("USA, BIP", "USA, GDP"), us_year)),
  leitao(us_roads) |> mutate(id = "us_roads", label = tr("USA, Straßenmeilen", "USA, road miles")),
  leitao(oecd_us_patents) |> mutate(id = "us_patents",
                                    label = paste0(tr("USA, Patente ", "USA, patents "), oecd_year[["patents"]],
                                                  tr(" (OECD-FUAs)", " (OECD FUAs)"))),
  leitao(kreise) |> mutate(id = "kreise", label = paste0(tr("Kreise, BIP ", "Kreise, GDP "), kreis_year))
)
lf <- \(id) leitao_fits[leitao_fits$id == id, ]

# Guard: the ML fit recovers β = 1.15 from synthetic data drawn from the model itself.
set.seed(1)
synth_x <- us_gdp$x / exp(mean(log(us_gdp$x)))
synth_e <- synth_x^1.15
synth_s2 <- log1p(0.05 * synth_e^(1.5 - 2))
synth <- leitao(tibble(x = synth_x, y = rlnorm(length(synth_x), log(synth_e) - synth_s2 / 2, sqrt(synth_s2))))
stopifnot(covers(synth, 1.15))

# Shalizi (2011): how much of the spread in GDP per head does population explain?
shalizi_fit <- lm(log(y) ~ log(x), shalizi)
shalizi_r2 <- summary(shalizi_fit)$r.squared
shalizi_slope <- tibble(slope = coef(shalizi_fit)[[2]], lo = confint(shalizi_fit)[2, 1],
                        hi = confint(shalizi_fit)[2, 2])

# Figure labels, used by more than one chunk.
indicator_label <- c(gdp = tr("BIP", "GDP"), patents = tr("Patente", "Patents"),
                     area = tr("Bebaute Fläche", "Built-up area"))
quantity_label <- c(area = tr("Fläche", "Area"), network = tr("Straßennetz", "Road network"),
                    interactions = tr("Begegnungen", "Encounters"))

# Prose helpers: countries whose CI holds 1, interval widths, sizes.
holds_one <- \(ind) with(filter(oecd_countries, indicator == ind), country[lo <= 1 & 1 <= hi])
# Country names for the codes in the text; unknown codes stay codes.
country_names <- tr(
  c(DE = "Deutschland", ES = "Spanien", FR = "Frankreich", IT = "Italien", JPN = "Japan", PL = "Polen",
    TR = "Türkei", UK = "Vereinigtes Königreich", USA = "USA", MEX = "Mexiko", KOR = "Südkorea"),
  c(DE = "Germany", ES = "Spain", FR = "France", IT = "Italy", JPN = "Japan", PL = "Poland",
    TR = "Türkiye", UK = "the United Kingdom", USA = "USA", MEX = "Mexico", KOR = "South Korea"))
cname <- \(x) unname(coalesce(country_names[x], x))
and_list <- \(x) if (length(x) < 2) x else paste(paste(head(x, -1), collapse = ", "), tr("und", "and"), tail(x, 1))
width <- \(x) x$hi - x$lo
de_fuas <- filter(oecd$gdp, country == "DE")
# Plug the measured built-up-area exponent in as α: what network and encounters would the model expect?
alpha_obs <- oecd_fe$area$slope
net_pred <- (1 + alpha_obs) / 2
int_pred <- (3 - alpha_obs) / 2

# The prose states these in words; a data change must fail the render, not print a false sentence.
stopifnot(
  # model: the simulation returns what it was built to return
  all(abs(sim_fits$slope - sim_fits$theory) < 0.05),
  s(1, "interactions")$slope < s(a_23, "interactions")$slope,
  # outputs: GDP and patents grow faster than population, under country fixed effects
  oecd_fe$gdp$lo > 1, oecd_fe$patents$lo > 1,
  oecd_fe$patents$slope > oecd_fe$gdp$slope,
  oecd_fe$gdp$hi < 7 / 6,                          # GDP: below 7/6
  covers(oecd_fe$patents, 7 / 6) | oecd_fe$patents$lo > 7 / 6,
  # infrastructure: built-up area below 1, its CI holds 5/6 but not 2/3; roads below 1
  oecd_fe$area$hi < 1, !covers(oecd_fe$area, 2 / 3), covers(oecd_fe$area, 5 / 6),
  us$roads$hi < 1, us$gdp$lo > 1,
  # delineation, same year: each German interval holds the other's estimate (no detectable difference),
  # both below 7/6
  covers(kreis_same, fua_de$slope), covers(fua_de, kreis_same$slope),
  kreis_same$hi < 7 / 6, fua_de$hi < 7 / 6,
  # year: over 20+ complete Kreis years the slope stays above 1 and moves little; every CI's lower
  # bound sits at the edge of 1, and at least one year's CI holds 1
  nrow(kreis_years) >= 20, all(kreis_years$slope > 1), diff(range(kreis_years$slope)) < 0.03,
  all(abs(kreis_years$lo - 1) < 0.02), kreis_holds > 0,
  lf("us_patents")$slope < lf("us_patents")$ols,    # ML lowers the US patent exponent
  lf("kreise")$lo > 1,                              # Kreise: ML interval just above 1
  # Leitão: ΔBIC favours β ≠ 1 for the three US sets, not for the Kreise
  all(leitao_fits$dbic[leitao_fits$id != "kreise"] > 0), lf("kreise")$dbic < 2,
  all(oecd_countries$hi[oecd_countries$indicator == "area"] < 1),  # every country's area CI below 1
  width(oecd_fe$patents) > width(oecd_fe$gdp),     # patents: wider interval than GDP
  # measured α: roads below the model, GDP slightly above (α_obs has its own error, so only "slightly")
  us$roads$hi < net_pred, oecd_fe$gdp$slope > int_pred, oecd_fe$gdp$slope - int_pred < 0.05,
  all(leitao_fits$delta < 2),                      # point estimates below 2 ...
  lf("us_roads")$delta_hi < 2,                     # ... but only the roads' interval excludes 2
  all(leitao_fits$delta_hi[leitao_fits$id != "us_roads"] >= 2),
  # the prose lists the countries whose CI holds 1: the list must not be empty
  length(holds_one("gdp")) > 0, length(holds_one("patents")) > 0,
  # Shalizi: population explains a minority of the spread in GDP per head
  shalizi_r2 < 0.5
)

## ---- drops
drops |>
  mutate(year = replace_na(as.character(year), "–")) |>
  knitr::kable(col.names = c(tr("Daten", "Data"), tr("Jahr", "Year"), tr("Zeilen", "Rows"),
                             tr("ohne Bevölkerung", "No population"), tr("Wert fehlt", "Value missing"),
                             tr("≤ 0 oder ∞", "≤ 0 or ∞"), tr("genutzt", "Kept")),
               format.args = list(big.mark = big, decimal.mark = dec))

## ---- model
sim_fits |>
  mutate(row = fct_rev(fct_inorder(paste0(quantity_label[quantity], ", α = ", fmt(alpha))))) |>
  ggplot(aes(y = row)) +
  geom_vline(xintercept = 1, colour = grey, linetype = "dotted") +
  geom_point(aes(x = theory, shape = tr("Theorie", "Theory")), colour = orange, size = 4, stroke = 1) +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.2, colour = blue, orientation = "y") +
  geom_point(aes(x = slope, shape = tr("Simulation, 95-%-KI", "Simulation, 95 % CI")), colour = blue, size = 2) +
  scale_shape_manual(NULL, values = c(16, 4)) +
  labs(x = tr("Exponent gegen die Einwohnerzahl n", "Exponent against population n"), y = NULL)

## ---- oecd
bind_rows(
  imap(oecd_fe, \(x, ind) mutate(x, indicator = ind, country = tr("alle (Länder-FE)", "all (country FE)"))) |>
    list_rbind(),
  oecd_countries
) |>
  mutate(indicator = factor(indicator_label[indicator], indicator_label),
         row = fct_rev(fct_inorder(paste0(country, " (", n, ")"))),
         kind = if_else(str_detect(country, "FE"), tr("Länder-FE", "Country FE"), tr("ein Land", "One country"))) |>
  ggplot(aes(slope, row)) +
  geom_vline(xintercept = 1, colour = grey, linetype = "dotted") +
  geom_vline(xintercept = c(5 / 6, 7 / 6), colour = orange, linetype = "dashed") +
  geom_errorbar(aes(xmin = lo, xmax = hi, colour = kind), width = 0.25, orientation = "y") +
  geom_point(aes(colour = kind), size = 2) +
  facet_wrap(~indicator, ncol = 1, scales = "free_y") +
  scale_colour_manual(NULL, values = setNames(c("black", blue),
                                              c(tr("Länder-FE", "Country FE"), tr("ein Land", "One country")))) +
  scale_x_continuous(sec.axis = dup_axis(breaks = c(5 / 6, 1, 7 / 6), labels = c("5/6", "1", "7/6"), name = NULL)) +
  labs(x = tr("Exponent β mit 95-%-KI", "Exponent β with 95 % CI"), y = NULL)

## ---- oecd-scatter
# Country fixed effects in a picture: each country's mean removed from log x and log y.
imap(oecd, \(d, ind) d |>
  mutate(lx = log10(x) - mean(log10(x)), ly = log10(y) - mean(log10(y)), .by = country) |>
  mutate(indicator = ind)) |>
  list_rbind() |>
  mutate(indicator = factor(indicator_label[indicator], indicator_label)) |>
  ggplot(aes(lx, ly)) +
  geom_abline(slope = 1, colour = grey, linetype = "dotted") +
  geom_point(size = 0.7, alpha = 0.35, colour = blue) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = "black", linewidth = 0.6) +
  facet_wrap(~indicator, nrow = 1) +
  labs(x = tr("log10 Einwohner, minus Landesmittel", "log10 population, minus country mean"),
       y = tr("log10 Größe, minus Landesmittel", "log10 quantity, minus country mean"))

## ---- usa
bind_rows(
  us_gdp |> mutate(panel = paste0(tr("BIP ", "GDP "), us_year, ", β = ", fmt(us$gdp$slope))),
  us_roads |> mutate(panel = paste0(tr("Straßenmeilen ", "Road miles "), us_year, ", β = ", fmt(us$roads$slope)))
) |>
  ggplot(aes(x, y)) +
  geom_point(size = 0.7, alpha = 0.4, colour = blue) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = "black", linewidth = 0.6) +
  facet_wrap(~panel, scales = "free_y") +
  log_x +
  log_y +
  labs(x = tr("Einwohner (log)", "Population (log)"), y = tr("Wert (log)", "Value (log)"))

## ---- delineation
bind_rows(
  kreise_fua_year |> mutate(panel = paste0("Kreise ", oecd_year[["gdp"]], ", β = ", fmt(kreis_same$slope))),
  filter(oecd$gdp, country == "DE") |>
    mutate(panel = paste0(tr("FUAs ", "FUAs "), oecd_year[["gdp"]], ", β = ", fmt(fua_de$slope)))
) |>
  mutate(panel = fct_inorder(panel)) |>
  ggplot(aes(x, y)) +
  geom_point(size = 0.8, alpha = 0.45, colour = blue) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = "black", linewidth = 0.6) +
  facet_wrap(~panel, scales = "free_y") +
  log_x +
  log_y +
  labs(x = tr("Einwohner (log)", "Population (log)"), y = tr("BIP (log)", "GDP (log)"))

## ---- leitao
leitao_fits |>
  transmute(label, n, ols = fmt(ols), ml = est(leitao_fits),
            delta = est(tibble(slope = delta, lo = delta_lo, hi = delta_hi)), dbic = sfmt(dbic, 1)) |>
  knitr::kable(col.names = c(tr("Daten", "Data"), "n", "β (OLS)", tr("β (ML, 95-%-KI)", "β (ML, 95 % CI)"),
                             tr("δ (95-%-KI)", "δ (95 % CI)"), "ΔBIC"), align = "lrrrrr")

## ---- shalizi
ggplot(shalizi, aes(x, y)) +
  geom_point(size = 0.8, alpha = 0.45, colour = blue) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = "black", linewidth = 0.6) +
  log_x +
  log_y +
  labs(x = tr("Einwohner (log)", "Population (log)"),
       y = tr("BIP je Kopf (USD, log)", "GDP per head (USD, log)"))
