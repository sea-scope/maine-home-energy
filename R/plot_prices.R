# ==============================================================================
# Retail prices by fuel, Maine / New England, stacked panels
#
# The plain prices, before any efficiency or COP adjustment: what shows up on a
# bill or at the pump. The fuels are sold in different units ($/gallon, $/kWh,
# $/Mcf), so each unit gets its own panel on a shared time axis rather than
# forcing them onto one y axis:
#
#   panel 1  $/gallon  Maine residential heating oil (excl. tax)
#                      New England on-highway diesel (incl. tax)
#   panel 2  $/kWh     Maine residential electricity, all-in
#   panel 3  $/Mcf     Maine residential natural gas, heating-season months
#
# Reads heating oil, electricity and gas from the CSVs that
# R/energy_comparison_no_resistance.R writes. Diesel is pulled here, because no
# other script uses it.
#
# Run from RStudio with maine-home-energy.Rproj open, or via R/run_all.R (after
# the energy comparison script, so a REFRESH has already updated the oil,
# electricity and gas CSVs).
# ==============================================================================

library(tidyverse)

# ---- Working directory -------------------------------------------------------
# Repo-relative paths; open maine-home-energy.Rproj first. No setwd().
stopifnot(
  "data/heating_oil_weekly.csv not found -- open maine-home-energy.Rproj first" =
    file.exists("data/heating_oil_weekly.csv")
)

# ---- 0. Settings -------------------------------------------------------------

# TRUE re-pulls New England diesel from the EIA v2 API and overwrites
# data/diesel_weekly.csv. Oil, electricity and gas are NOT pulled here; they come
# from the energy comparison script's refresh. Needs EIA_API_KEY (~/.Renviron).
# run_all.R sets REFRESH once for every script; on a standalone run, set it here.
if (!exists("REFRESH")) REFRESH <- FALSE
message("REFRESH = ", REFRESH)

oil_csv    <- "data/heating_oil_weekly.csv"   # from the energy comparison script
energy_csv <- "data/energy_prices.csv"        # electricity + gas, same source
diesel_csv <- "data/diesel_weekly.csv"        # written below

# Window: 2015 onward, where all four series overlap (electricity and gas
# monthly history starts 2015-01).
x_min <- as.Date("2015-01-01")

# Gas: heating-season months only, same rule as the energy comparison. Summer
# $/Mcf runs $30-45 because the fixed monthly customer charge is spread over
# almost no gas; that is a billing artifact, not the price of heating gas.
heating_months <- c(10, 11, 12, 1, 2, 3, 4)

# Break a line wherever consecutive readings are more than this many days apart
# (oil's summer survey blackout; the gas heating-season filter). Same threshold
# as the energy comparison.
max_gap_days <- 70

series_colors <- c(
  heating_oil = "#2a78d6",   # oil blue, as in the energy comparison
  diesel      = "#e8743b",   # orange
  electricity = "#16a085",   # teal, the heat pump colour
  natural_gas = "#8e44ad"    # purple
)
series_labels <- c(
  heating_oil = "Maine heating oil, residential (excl. tax)",
  diesel      = "New England on-highway diesel (incl. tax)",
  electricity = "Maine electricity, residential all-in",
  natural_gas = "Maine natural gas, residential (heating season)"
)

# Panel titles carry the units, since each panel has its own y axis.
panel_labels <- c(
  gallon = "Heating oil and diesel, $ per gallon",
  kwh    = "Electricity, $ per kWh",
  mcf    = "Natural gas, $ per Mcf (thousand cubic feet)"
)

# ---- 1. Refresh diesel from the EIA v2 API (only if REFRESH) -----------------

# NEW ENGLAND on-highway diesel, weekly retail, $/gallon, INCLUDES taxes.
#   route  petroleum/pri/gnd/data/   (Gasoline and Diesel Fuel Update)
#   facets series = EMD_EPD2D_PTE_R1X_DPG
#   data   value
# EIA changed its diesel retail methodology 2022-06-13; values across that date
# are not strictly comparable.
if (REFRESH) {
  library(httr2)

  key <- Sys.getenv("EIA_API_KEY")
  stopifnot("EIA_API_KEY is not set" = nzchar(key))

  message("pulling New England on-highway diesel (petroleum/pri/gnd, EMD_EPD2D_PTE_R1X_DPG)")

  resp_diesel <- request("https://api.eia.gov/v2/petroleum/pri/gnd/data/") |>
    req_url_query(
      api_key            = key,
      frequency          = "weekly",
      `data[0]`          = "value",
      `facets[series][]` = "EMD_EPD2D_PTE_R1X_DPG",
      start              = "2007-01-01",
      length             = 5000
    ) |>
    req_timeout(60) |>
    req_perform()

  rows_diesel <- resp_body_json(resp_diesel)$response$data

  # An empty result means the route or series id is wrong, not that there is no
  # diesel. Stop rather than overwrite the CSV with nothing.
  stopifnot("diesel pull returned no rows -- check route/series id" =
              length(rows_diesel) > 0)

  diesel_new <- tibble(
    week_ending        = as.Date(map_chr(rows_diesel, "period")),
    series             = "diesel_ne_onhighway",
    dollars_per_gallon = map_dbl(rows_diesel, function(r) {
      if (is.null(r$value)) NA_real_ else as.numeric(r$value)
    })
  ) |>
    filter(!is.na(dollars_per_gallon)) |>
    arrange(week_ending)

  if (file.exists(diesel_csv)) {
    old_n <- nrow(read_csv(diesel_csv, show_col_types = FALSE))
    message("diesel rows: ", old_n, " -> ", nrow(diesel_new))
  }

  write_csv(diesel_new, diesel_csv)
  message("wrote ", nrow(diesel_new), " rows to ", diesel_csv)
}

stopifnot(
  "data/diesel_weekly.csv not found -- run once with REFRESH <- TRUE" =
    file.exists(diesel_csv)
)

# ---- 2. Load all four series into one long frame -----------------------------

# Columns: date, series (colour key), panel (unit key), price.
oil <- read_csv(oil_csv, show_col_types = FALSE) |>
  transmute(date = as.Date(week_ending), series = "heating_oil", panel = "gallon",
            price = dollars_per_gallon)

diesel <- read_csv(diesel_csv, show_col_types = FALSE) |>
  transmute(date = as.Date(week_ending), series = "diesel", panel = "gallon",
            price = dollars_per_gallon)

energy <- read_csv(energy_csv, show_col_types = FALSE) |>
  mutate(date = as.Date(date))

elec <- energy |>
  filter(series == "electricity_me_residential") |>
  transmute(date, series = "electricity", panel = "kwh", price)

gas <- energy |>
  filter(series == "natural_gas_me_residential",
         month(date) %in% heating_months) |>
  transmute(date, series = "natural_gas", panel = "mcf", price)

prices <- bind_rows(oil, diesel, elec, gas) |>
  filter(date >= x_min) |>
  arrange(series, date)

prices |> count(series, name = "rows") |> print()

# ---- 3. Break lines across gaps ----------------------------------------------

# Insert one NA a day before each resumption so geom_line does not bridge the
# summer gaps.
gap_breaks <- prices |>
  group_by(series, panel) |>
  mutate(gap = as.numeric(date - lag(date))) |>
  filter(!is.na(gap), gap > max_gap_days) |>
  transmute(date = date - 1, price = NA_real_) |>
  ungroup()

prices_plot <- bind_rows(prices, gap_breaks) |>
  arrange(series, date) |>
  mutate(
    series = factor(series, levels = names(series_colors)),
    panel  = factor(panel, levels = names(panel_labels), labels = panel_labels)
  )
message(nrow(gap_breaks), " line breaks inserted")

# ---- 4. Figure ---------------------------------------------------------------

# One panel per unit, stacked, shared x axis, free y axis. Each y axis starts at
# zero so the panels show price level honestly, not just wiggle.
p_prices <- ggplot(prices_plot, aes(date, price, colour = series)) +
  geom_line(linewidth = 0.6, na.rm = TRUE) +
  facet_wrap(~ panel, ncol = 1, scales = "free_y") +
  scale_colour_manual(values = series_colors, labels = series_labels,
                      name = NULL) +
  scale_y_continuous(labels = scales::label_dollar(accuracy = 0.01),
                     limits = c(0, NA), expand = expansion(c(0, 0.08))) +
  scale_x_date(date_breaks = "1 year", date_labels = "%Y",
               expand = expansion(c(0.01, 0.01))) +
  guides(colour = guide_legend(nrow = 2)) +
  labs(
    title    = "Retail energy prices, Maine and New England",
    subtitle = "Each panel in its own units. Not comparable across panels; see the delivered-heat figure for that.",
    x        = NULL,
    y        = NULL,
    caption  = paste0(
      "Source: U.S. Energy Information Administration (EIA). Heating oil weekly, surveyed Oct-Mar only. ",
      "Diesel weekly. Electricity and gas monthly.\n",
      "Gas shows heating-season months (Oct-Apr) only. Nominal dollars."
    )
  ) +
  theme_minimal(base_size = 11) +
  theme(
    legend.position    = "top",
    legend.justification = "left",
    panel.grid.minor   = element_blank(),
    panel.grid.major.x = element_blank(),
    strip.text         = element_text(hjust = 0, face = "bold"),
    plot.title         = element_text(face = "bold")
  )

ggsave("figs/prices.png", p_prices, width = 11, height = 8.5, dpi = 150)
message("wrote figs/prices.png")

# ---- 5. Latest reading per series (printed) ----------------------------------

latest <- prices |>
  group_by(series) |>
  slice_max(date, n = 1) |>
  ungroup() |>
  select(series, date, price)

cat("\n==== Latest price per series ====\n")
print(latest)
