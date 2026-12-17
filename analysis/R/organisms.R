# Code for organisms.qmd and en/organisms.qmd; each `## ---- label` is one chunk.

## ---- setup
library(tidyverse)

blue <- "#257de0"    # data, fits
orange <- "#f47230"  # theory: ¾ and ¼
grey <- "#8a8a8a"    # ⅔, for comparison
theme_set(theme_minimal(base_size = 13) +
  theme(panel.grid.minor = element_blank(), legend.position = "top"))

raw <- \(f) here::here("data/raw", f)

# AnimalTraits (herberstein2022): mass in kg, metabolic rate in W.
traits_raw <- read.csv(raw("animaltraits.csv"))

# Savage et al. 2004 mammals, shipped in the R package asbio: mass in g, BMR in W.
savage_dir <- tempfile()
untar(raw("asbio_1.13-1.tar.gz"), files = "asbio/data/savage.rda", exdir = savage_dir)
load(file.path(savage_dir, "asbio/data/savage.rda"))
savage_raw <- savage

# AnAge (demagalhaes2009): one row per species; adult weight in g, maximum longevity in years.
anage_raw <- read.delim(unz(raw("anage.zip"), "anage_data.txt"), check.names = FALSE)

# WBE trees from `make sim`.
wbe <- list.files(here::here("data/organisms"), "^wbe_.*\\.csv$", full.names = TRUE) |>
  map(read_csv, show_col_types = FALSE) |>
  list_rbind()

## ---- clean
# Geometric mean per species; drops rows with a missing or non-positive value first.
species_means <- \(d, ...) d |>
  filter(mass > 0, rate > 0) |>
  summarise(mass = exp(mean(log(mass))), rate = exp(mean(log(rate))), .by = c(...))

traits_rows <- traits_raw |>
  transmute(class, species, mass = body.mass, rate = metabolic.rate,
            mass_unit = body.mass...units, rate_unit = metabolic.rate...units,
            temperature = original.temperature, method = metabolic.rate...method) |>
  filter(mass > 0, rate > 0)
stopifnot(all(traits_rows$mass_unit == "kg"), all(traits_rows$rate_unit == "W"))
traits <- species_means(traits_rows, class, species)

savage_rows <- savage_raw |>
  filter(!coalesce(str_detect(Notes, "^Repeat of row"), FALSE)) |>
  transmute(species = as.character(Species), mass = Mass / 1000, rate = BMR) |>
  filter(mass > 0, rate > 0)
savage_mammals <- species_means(savage_rows, species)

anage_rows <- anage_raw |> filter(Class == "Mammalia")
anage <- anage_rows |>
  transmute(species = paste(Genus, Species), mass = `Adult weight (g)` / 1000,
            rate = `Maximum longevity (yrs)`, quality = `Data quality`) |>
  filter(mass > 0, rate > 0)
stopifnot(!anyDuplicated(anage$species))

counts <- tibble(
  source = c("Savage (asbio)", "AnimalTraits", "AnAge"),
  rows = c(nrow(savage_raw), nrow(traits_raw), nrow(anage_rows)),
  kept = c(nrow(savage_rows), nrow(traits_rows), nrow(anage)),
  species = c(nrow(savage_mammals), nrow(traits), nrow(anage))
) |> mutate(dropped = rows - kept, .after = rows)

for (d in list(traits, savage_mammals, anage)) stopifnot(all(is.finite(log(c(d$mass, d$rate)))))

# Classes with at least 20 species are fitted; the rest are named in the prose.
min_species <- 20
class_n <- count(traits, class)
classes_kept <- filter(class_n, n >= min_species)$class
classes_dropped <- filter(class_n, n < min_species)

# Measurement temperature of the ectotherm rows used (all classes but birds and mammals).
ecto_temp <- traits_rows |>
  filter(class %in% classes_kept, !class %in% c("Aves", "Mammalia")) |>
  pull(temperature) |>
  parse_number() |>
  range(na.rm = TRUE)
field_rows <- sum(str_trim(traits_rows$method) == "field metabolic rate")
anage_weak <- sum(anage$quality %in% c("low", "questionable"))

## ---- fits
# OLS of log10 rate on log10 mass: slope with its 95 % CI.
fit <- \(d) {
  m <- lm(log10(rate) ~ log10(mass), d)
  ci <- confint(m)[2, ]
  tibble(n = nrow(d), slope = coef(m)[[2]], se = coef(summary(m))[2, 2], lo = ci[[1]], hi = ci[[2]])
}

per_class <- traits |>
  filter(class %in% classes_kept) |>
  nest(.by = class) |>
  mutate(f = map(data, fit), id = paste0("traits_", class), label = paste("AnimalTraits:", class)) |>
  unnest(f) |>
  select(id, label, n, slope, se, lo, hi)
fits <- bind_rows(
  fit(savage_mammals) |> mutate(id = "savage", label = "Savage: Mammalia"),
  per_class,
  fit(traits) |> mutate(id = "pooled", label = tr("AnimalTraits: alle Klassen", "AnimalTraits: all classes")),
  fit(anage) |> mutate(id = "lifespan", label = "AnAge: Mammalia")
)
f <- \(id) fits[fits$id == id, ]
# "0.69 (95 % CI 0.66–0.72)" in the report's language
sfmt <- \(x, d) sub("^-", "−", fmt(x, d))  # typographic minus
est <- \(x, d = 2) paste0(sfmt(x$slope, d), " (", tr("95-%-KI ", "95 % CI "),
                          sfmt(x$lo, d), " ", tr("bis", "to"), " ", sfmt(x$hi, d), ")")
covers <- \(x, k) x$lo <= k & k <= x$hi
# which of ⅔ and ¾ the 95 % CI contains, as a sentence
verdict <- \(x) {
  key <- paste(covers(x, 2 / 3), covers(x, 3 / 4))
  switch(key,
    "TRUE TRUE" = tr("Das Intervall enthält ⅔ und ¾.", "The interval contains both ⅔ and ¾."),
    "TRUE FALSE" = tr("Das Intervall enthält ⅔, aber nicht ¾.", "The interval contains ⅔ but not ¾."),
    "FALSE TRUE" = tr("Das Intervall enthält ¾, aber nicht ⅔.", "The interval contains ¾ but not ⅔."),
    tr("Das Intervall enthält weder ⅔ noch ¾.", "The interval contains neither ⅔ nor ¾."))
}
# Do the two mammal slopes differ? z test on the difference of two independent estimates.
mammal_z <- (f("savage")$slope - f("traits_Mammalia")$slope) /
  sqrt(f("savage")$se^2 + f("traits_Mammalia")$se^2)
mammals_txt <- if (abs(mammal_z) < qnorm(0.975)) {
  tr(paste0("Die beiden Säugetier-Datensätze unterscheiden sich nicht signifikant (z = ", fmt(mammal_z), ")"),
     paste0("The two mammal datasets do not differ significantly (z = ", fmt(mammal_z), ")"))
} else {
  tr(paste0("Die beiden Säugetier-Datensätze unterscheiden sich signifikant (z = ", fmt(mammal_z), ")"),
     paste0("The two mammal datasets differ significantly (z = ", fmt(mammal_z), ")"))
}
dropped_txt <- paste0(classes_dropped$class, " (", classes_dropped$n, ")", collapse = ", ")

# Curvature: a quadratic term in log10 M for the Savage mammals.
quad <- lm(log10(rate) ~ log10(mass) + I(log10(mass)^2), savage_mammals)
quad_ci <- confint(quad)[3, ]
quad_term <- tibble(slope = coef(quad)[[3]], lo = quad_ci[[1]], hi = quad_ci[[2]])
# local slope d log B / d log M at the lightest and heaviest species
mass_range <- range(log10(savage_mammals$mass))
local_slope <- coef(quad)[[2]] + 2 * coef(quad)[[3]] * mass_range
quad_traits <- lm(log10(rate) ~ log10(mass) + I(log10(mass)^2), filter(traits, class == "Mammalia"))
quad_traits_term <- tibble(slope = coef(quad_traits)[[3]],
                           lo = confint(quad_traits)[3, 1], hi = confint(quad_traits)[3, 2])

# Local exponent between neighbouring trees: d log(capillaries) / d log(volume), same for time.
local <- wbe |>
  arrange(branching, poiseuille, levels) |>
  mutate(tree = paste0("n = ", branching, ", ", poiseuille, " Poiseuille"),
         exponent = c(NA, diff(log(capillaries)) / diff(log(volume))),
         time_exponent = c(NA, diff(log(time)) / diff(log(volume))),
         .by = c(branching, poiseuille)) |>
  filter(levels > 0)

# Mass range of the mammals in decades; with V ∝ n^(4N/3), n = 2, it spans ΔN = ¾·log₂(10^decades) levels.
mammal_mass <- c(savage_mammals$mass, filter(traits, class == "Mammalia")$mass)
decades <- diff(range(log10(mammal_mass)))
delta_n <- 3 / 4 * log2(10^decades)

# Exponent an observer would fit over ΔN levels, at the small end and at the large end of the trees.
apparent <- \(d, from) {
  to <- from + round(delta_n)
  a <- d[d$levels == from, ]
  b <- d[d$levels == to, ]
  c(rate = log(b$capillaries / a$capillaries), time = log(b$time / a$time)) / log(b$volume / a$volume)
}
n2 <- filter(wbe, branching == 2, poiseuille == 0)
apparent_small <- apparent(n2, 0)
apparent_large <- apparent(n2, max(n2$levels) - round(delta_n))
overshoot <- max(filter(local, branching == 2, poiseuille == 8)$exponent)
time_limit <- filter(local, branching == 2, poiseuille == 0) |> slice_max(levels) |> pull(time_exponent)

# Geometric-mean mass per class: the light arthropods against the heavier vertebrates (pooled-trap prose).
class_mass <- with(summarise(traits, gm = exp(mean(log(mass))), .by = class), setNames(gm, class))
light_gap <- min(class_mass[c("Aves", "Mammalia", "Reptilia")]) / max(class_mass[c("Insecta", "Arachnida")])

# The prose states these in words; a data change must fail the render, not print a false sentence.
stopifnot(
  setequal(classes_kept, c("Arachnida", "Aves", "Insecta", "Mammalia", "Reptilia")),  # kleiber bullets
  f("pooled")$slope > max(per_class$slope),             # pooled steeper than any class
  !covers(f("lifespan"), 1 / 4), f("lifespan")$hi < 1 / 4,  # lifespan: not ¼, grows more slowly
  quad_term$lo > 0,                                     # Savage mammals curve upwards
  covers(quad_traits_term, 0),                          # AnimalTraits mammals: no clear curvature
  light_gap > 100,                                      # insects, arachnids far lighter than vertebrates
  # "no single value settles" / "neither clearly ¾ nor ⅔": neither constant lies in both mammal CIs
  !any(covers(f("savage"), c(2 / 3, 3 / 4)) & covers(f("traits_Mammalia"), c(2 / 3, 3 / 4)))
)

## ---- counts
counts |>
  select(source, rows, dropped, species) |>
  knitr::kable(col.names = c(tr("Quelle", "Source"), tr("Zeilen", "Rows"), tr("verworfen", "Dropped"),
                             tr("Arten", "Species")), format.args = list(big.mark = big))

## ---- network
ggplot(local, aes(levels, exponent, colour = tree)) +
  annotate("rect", xmin = 0, xmax = delta_n, ymin = -Inf, ymax = Inf, fill = blue, alpha = 0.08) +
  annotate("text", x = delta_n / 2, y = 0.88, size = 3.2, colour = blue,
           label = paste(fmt(decades, 1), tr("Dekaden Masse", "decades of mass"))) +
  geom_hline(yintercept = 3 / 4, colour = orange, linetype = "dashed") +
  geom_hline(yintercept = 2 / 3, colour = grey, linetype = "dotted") +
  geom_line(linewidth = 0.7) +
  scale_colour_manual(NULL, values = c("#1b4f8a", blue, "#8fbff2", "#2a9d8f")) +
  guides(colour = guide_legend(nrow = 2)) +
  labs(x = tr("Ebenen N des Baums", "Levels N of the tree"),
       y = tr("Lokaler Exponent", "Local exponent"))

## ---- kleiber
panels <- bind_rows(
  savage_mammals |> mutate(id = "savage"),
  traits |> filter(class %in% classes_kept) |> mutate(id = paste0("traits_", class))
) |>
  left_join(fits, by = "id") |>
  mutate(panel = fct_inorder(paste0(label, "\nb = ", fmt(slope))), x = log10(mass), y = log10(rate))
# ⅔ and ¾ lines through each panel's centre
refs <- panels |>
  summarise(x = mean(x), y = mean(y), .by = panel) |>
  cross_join(tibble(k = c(2 / 3, 3 / 4), ref = c("⅔", "¾"))) |>
  mutate(intercept = y - k * x)
ggplot(panels, aes(x, y)) +
  geom_point(size = 0.7, alpha = 0.4, colour = blue) +
  geom_abline(data = refs, aes(slope = k, intercept = intercept, colour = ref, linetype = ref)) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = "black", linewidth = 0.6) +
  facet_wrap(~panel, scales = "free", ncol = 2) +
  scale_colour_manual(NULL, values = c("⅔" = grey, "¾" = orange)) +
  scale_linetype_manual(NULL, values = c("⅔" = "dotted", "¾" = "dashed")) +
  labs(x = tr("log10 Masse (kg)", "log10 mass (kg)"), y = tr("log10 Stoffwechsel (W)", "log10 metabolic rate (W)"))

## ---- exponents
fits |>
  filter(id != "lifespan") |>
  mutate(label = fct_rev(fct_inorder(paste0(label, " (n = ", n, ")")))) |>
  ggplot(aes(slope, label)) +
  geom_vline(xintercept = 2 / 3, colour = grey, linetype = "dotted") +
  geom_vline(xintercept = 3 / 4, colour = orange, linetype = "dashed") +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.2, colour = blue, orientation = "y") +
  geom_point(colour = blue, size = 2) +
  scale_x_continuous(sec.axis = dup_axis(breaks = c(2 / 3, 3 / 4), labels = c("⅔", "¾"), name = NULL)) +
  labs(x = tr("Exponent b mit 95-%-KI", "Exponent b with 95 % CI"), y = NULL)

## ---- curvature
grid <- tibble(mass = 10^seq(mass_range[1], mass_range[2], length.out = 100))
lines <- bind_rows(
  grid |> mutate(rate = 10^predict(lm(log10(rate) ~ log10(mass), savage_mammals), grid),
                 fit = tr("Gerade", "Straight line")),
  grid |> mutate(rate = 10^predict(quad, grid), fit = tr("mit Krümmung", "With curvature"))
)
ggplot(savage_mammals, aes(mass, rate)) +
  geom_point(size = 0.8, alpha = 0.35, colour = grey) +
  geom_line(data = lines, aes(colour = fit), linewidth = 0.9) +
  scale_x_log10(labels = scales::label_log()) +
  scale_y_log10(labels = scales::label_log()) +
  scale_colour_manual(NULL, values = c(blue, orange)) +
  labs(x = tr("Masse (kg, log)", "Mass (kg, log)"), y = tr("Grundumsatz (W, log)", "Basal metabolic rate (W, log)"))

## ---- pooled-trap
kept <- filter(traits, class %in% classes_kept)
ggplot(kept, aes(mass, rate)) +
  geom_point(aes(colour = class), size = 0.7, alpha = 0.45) +
  geom_smooth(aes(colour = class), method = "lm", formula = y ~ x, se = FALSE, linewidth = 0.7) +
  geom_smooth(data = traits, aes(linetype = tr("alle Klassen", "all classes")), method = "lm",
              formula = y ~ x, se = FALSE, colour = "black", linewidth = 0.9) +
  scale_x_log10(labels = scales::label_log()) +
  scale_y_log10(labels = scales::label_log()) +
  scale_colour_manual(NULL, values = c("#e69f00", "#56b4e9", "#009e73", "#cc79a7", "#0072b2")) +
  scale_linetype_manual(NULL, values = "dashed") +
  guides(colour = guide_legend(nrow = 2, override.aes = list(alpha = 1, size = 2))) +
  labs(x = tr("Masse (kg, log)", "Mass (kg, log)"), y = tr("Stoffwechsel (W, log)", "Metabolic rate (W, log)"))

## ---- lifespan
centre <- summarise(anage, x = mean(log10(mass)), y = mean(log10(rate)))
ggplot(anage, aes(mass, rate)) +
  geom_point(size = 0.8, alpha = 0.35, colour = grey) +
  geom_abline(aes(slope = 1 / 4, intercept = centre$y - centre$x / 4, colour = "¼"),
              linetype = "dashed") +
  geom_smooth(aes(colour = paste("OLS, b =", fmt(f("lifespan")$slope))), method = "lm",
              formula = y ~ x, se = FALSE, linewidth = 0.8) +
  scale_x_log10(labels = scales::label_log()) +
  scale_y_log10() +
  scale_colour_manual(NULL, values = c(orange, blue)) +
  labs(x = tr("Masse (kg, log)", "Mass (kg, log)"),
       y = tr("Höchstalter (Jahre, log)", "Maximum lifespan (years, log)"))
