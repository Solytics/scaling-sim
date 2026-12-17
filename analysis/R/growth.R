# Code for growth.qmd and en/growth.qmd; each `## ---- label` is one chunk.

## ---- setup
library(tidyverse)

blue <- "#257de0"    # simulation
orange <- "#f47230"  # theory
grey <- "#8a8a8a"    # exponential, for comparison
theme_set(theme_minimal(base_size = 13) +
  theme(panel.grid.minor = element_blank(), legend.position = "top"))

# Inputs of `make sim`: a and m0 for every run, c per exponent b.
a <- 1
m0 <- 1
c_of <- c("0.75" = 0.1, "1" = 0.5, "1.25" = 0)

runs <- list.files(here::here("data/growth"), "^b[0-9.]+\\.csv$", full.names = TRUE) |>
  map(read_csv, show_col_types = FALSE) |>
  list_rbind()
cycles <- read_csv(here::here("data/growth/cycles.csv"), show_col_types = FALSE)

# Exact solution of dm/dt = a·m^b − c·m for b ≠ 1: u = m^(1−b) obeys du/dt = (1−b)(a − c·u).
m_exact <- \(t, b, c) {
  u0 <- m0^(1 - b)
  u <- if (c > 0) a / c - (a / c - u0) * exp(-(1 - b) * c * t) else u0 + (1 - b) * a * t
  u^(1 / (1 - b))
}

# Plateau run (b = ¾): asymptote M and the largest relative gap to the exact curve.
b_low <- 0.75
plateau <- filter(runs, b == b_low) |> mutate(exact = m_exact(t, b_low, c_of[["0.75"]]))
M <- (a / c_of[["0.75"]])^(1 / (1 - b_low))
plateau_err <- max(abs(plateau$m / plateau$exact - 1))
m_end <- last(plateau$m)
t_end <- last(plateau$t)
# time to reach half of M
t_half <- plateau$t[which(plateau$m >= M / 2)[1]]

# Blow-up run (b = 5/4, c = 0): t* = m0^(1−b) / (a(b−1)).
b_high <- 1.25
t_star <- m0^(1 - b_high) / (a * (b_high - 1))
blowup <- filter(runs, b == b_high)
m_cap <- last(blowup$m)
t_cap <- last(blowup$t)

# Cycles: mean ratio of successive durations against the exact factor 10^(−¼).
factor <- round(cycles$m_start[2] / cycles$m_start[1])  # set by `make sim --factor`
ratios <- cycles$duration[-1] / head(cycles$duration, -1)
ratio <- mean(ratios)
ratio_exact <- factor^(1 - b_high)
cycles_end <- last(cycles$start + cycles$duration)

## ---- plateau
plateau_label <- tr("Exakte Lösung (West 2001)", "Exact solution (West 2001)")
ggplot(plateau, aes(t)) +
  geom_hline(yintercept = M, linetype = "dashed", colour = grey) +
  geom_line(aes(y = exact, colour = plateau_label), linewidth = 2.2, alpha = 0.5) +
  geom_line(aes(y = m, colour = "Simulation"), linewidth = 0.6) +
  annotate("text", x = max(plateau$t), y = M, label = tr("Endmasse M", "Final mass M"),
           hjust = 1, vjust = 1.6, colour = grey) +
  scale_y_continuous(labels = scales::label_number(big.mark = big)) +
  scale_colour_manual(NULL, values = c(blue, orange) |> set_names("Simulation", plateau_label)) +
  labs(x = tr("Zeit t", "Time t"), y = tr("Masse m", "Mass m"))

## ---- three-regimes
regime_labels <- c("0.75" = "b = ¾", "1" = "b = 1", "1.25" = "b = 5/4")
runs |>
  mutate(regime = factor(regime_labels[as.character(b)], regime_labels)) |>
  filter(t <= 20) |>
  ggplot(aes(t, m, colour = regime)) +
  geom_vline(xintercept = t_star, linetype = "dashed", colour = orange) +
  annotate("text", x = t_star, y = 1e9, label = paste("t* =", fmt(t_star, 0)), hjust = -0.15, colour = orange) +
  geom_line(linewidth = 0.8) +
  scale_y_log10(labels = scales::label_log()) +
  scale_colour_manual(NULL, values = unname(c(blue, grey, orange)) |> set_names(regime_labels)) +
  labs(x = tr("Zeit t", "Time t"), y = tr("Masse m (log)", "Mass m (log)"))

## ---- cycles
cycle_label <- tr("Exakt: Faktor 10^(−¼) je Zyklus", "Exact: factor 10^(−¼) per cycle")
cycle_theory <- tibble(cycle = cycles$cycle, duration = cycles$duration[1] * ratio_exact^cycle)
ggplot(cycles, aes(cycle, duration)) +
  geom_line(data = cycle_theory, aes(colour = cycle_label), linewidth = 0.8) +
  geom_point(aes(colour = "Simulation"), size = 2.4) +
  scale_x_continuous(breaks = cycles$cycle) +
  scale_y_log10(labels = scales::label_number(decimal.mark = dec)) +
  scale_colour_manual(NULL, values = c(blue, orange) |> set_names("Simulation", cycle_label)) +
  labs(x = tr("Zyklus k", "Cycle k"), y = tr("Dauer des Zyklus (log)", "Cycle duration (log)"))
