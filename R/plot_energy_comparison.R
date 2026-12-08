# ==============================================================================
# Cost of delivered heat: oil vs electricity vs natural gas, Maine, over time
#
# Should a heat pump displace an oil boiler in Maine? Raw prices cannot answer
# that, because $/gallon, $/kWh and $/therm are not comparable quantities. This script puts
# every fuel on ONE axis: dollars per MMBTU of *delivered* heat -- the fuel's
# heat content times the appliance efficiency (or, for a heat pump, times its
# seasonal COP, which is greater than one because it moves heat, not makes it).
#
# Run from RStudio with maine-home-energy.Rproj open.
# Step through it. Nothing is wrapped in a function, so every intermediate
# object stays in the environment for inspection.
#
# The physics/efficiency assumptions are all in section 0 as named constants.
# They are the whole argument -- change them there and the plots and the
# snapshot table follow.
# ==============================================================================

library(tidyverse)

# ---- Working directory -------------------------------------------------------
# Uses project-relative paths ("data/...", "figs/..."). Open
# maine-home-energy.Rproj in RStudio first; that sets the working directory to
# the repo root. No setwd() here, so the scripts run wherever the repo is cloned.
stopifnot(
  "data/heating_oil_weekly.csv not found -- open maine-home-energy.Rproj first" =
    file.exists("data/heating_oil_weekly.csv")
)

# ---- 0. Settings and assumptions --------------------------------------------

# TRUE re-pulls heating oil, electricity and natural gas from the EIA v2 API and
# overwrites data/heating_oil_weekly.csv and data/energy_prices.csv. Needs a free
# key in EIA_API_KEY (put it in ~/.Renviron so it persists):
# https://www.eia.gov/opendata/register.php
# run_all.R can set REFRESH once to refresh every script at the same time; on a
# standalone run, set it here.
if (!exists("REFRESH")) REFRESH <- FALSE
message("REFRESH = ", REFRESH)

oil_csv    <- "data/heating_oil_weekly.csv"    # Maine heating oil, written below
energy_csv <- "data/energy_prices.csv"        # electricity + gas, written below

# -- Fuel energy content (physical constants; do not really change) -----------
BTU_PER_GAL_OIL   <- 138500   # No. 2 fuel oil, higher heating value
BTU_PER_KWH       <- 3412     # 1 kWh = 3412 BTU, exact by definition
BTU_PER_THERM     <- 100000   # 1 therm = 100,000 BTU, exact by definition
THERMS_PER_MCF    <- 10.37    # EIA heat content ~1.037 therm/CCF -> 10.37/Mcf
                              # (so 1 Mcf ~ 103,700 BTU/CCF x 10 = 1.037 MMBTU)

# -- Appliance efficiencies (THESE are the editable assumptions) --------------
# Oil boiler: three-pass cast iron, mid-efficiency. Nameplate combustion is
# ~86-87%, but SEASONAL efficiency is lower when the boiler also makes domestic
# hot water year round through an indirect tank: it short-cycles and stands by
# through the summer. 0.85 is a fair seasonal number; 0.80 for an older or
# oversized boiler.
EFF_OIL_BOILER <- 0.85

# Resistance electric (baseboard, electric water heater element): 100% of the
# kWh becomes heat in the room. This is the ceiling for electric heat cost and
# the floor for electric efficiency.
EFF_ELEC_RESISTANCE <- 1.00

# Cold-climate ductless heat pump, SEASONAL coefficient of performance. A COP of
# 2.5 means 2.5 units of heat delivered per unit of electricity bought. Modern
# cold-climate ductless units run ~3.0-3.5 in shoulder season and fall to ~2.0
# (sometimes below) in deep cold; 2.5 is a conservative Maine seasonal average.
# This single number is the entire heat-pump-vs-oil story -- sensitivity band
# below brackets it.
COP_HEATPUMP        <- 2.5
COP_HEATPUMP_COLD   <- 2.0    # deep-cold floor, for the sensitivity band
COP_HEATPUMP_SHLDR  <- 3.5    # shoulder-season ceiling, for the band

# Natural gas boiler: a NEW gas install here would be condensing (~0.95 AFUE),
# so that is the headline assumption. A standard atmospheric gas boiler is
# ~0.82; carried below only as an alternate. Chosen: condensing 0.95.
EFF_GAS_CONDENSING <- 0.95
EFF_GAS_STANDARD   <- 0.82    # alternate, not plotted

# -- Snapshot price points ----------------------------------------------------
# Oil price band for the snapshot table: 4.50-5.00 low, 5.50-6.50 mid, 7.00 spike.
oil_price_points <- c(4.50, 5.00, 5.50, 6.00, 6.50, 7.00)

# Maine residential electricity ALL-IN (supply + delivery + fixed charges),
# $/kWh. This MUST be all-in or the comparison is wrong: the standard-offer
# supply rate alone (~0.11-0.13/kWh) is roughly half the delivered price. Maine
# all-in has run ~0.28-0.34/kWh through 2025-26. Snapshot uses 0.30.
elec_price_snapshot <- 0.30

# Maine residential natural gas, winter delivered $/Mcf. Use a HEATING-SEASON
# value (~18/Mcf); summer $/Mcf balloons past $40 because the fixed monthly
# customer charge is spread over almost no volume -- see note in section 5.
gas_price_snapshot_mcf <- 18.00

# Colours: oil is blue; the two electric lines are the point of the
# figure (resistance red = the expensive way, heat pump teal = the cheap way);
# gas in purple.
fuel_colors <- c(
  oil               = "#2a78d6",
  elec_resistance   = "#c0392b",
  heatpump          = "#16a085",
  natural_gas       = "#8e44ad"
)
fuel_labels <- c(
  oil               = "Oil boiler (0.85)",
  elec_resistance   = "Electric resistance (1.0)",
  heatpump          = paste0("Heat pump (COP ", COP_HEATPUMP, ")"),
  natural_gas       = "Natural gas, condensing (0.95)"
)

# ---- 1. Refresh electricity + gas from the EIA v2 API (only if REFRESH) ------

# Two different v2 routes, verified 2026-09-17 against the EIA API browser:
#
#   ELECTRICITY, Maine residential monthly all-in price (cents/kWh):
#     route  electricity/retail-sales/data/
#     facets stateid = ME, sectorid = RES
#     data   price          (units: cents per kWh -> divide by 100 for $/kWh)
#     This is total residential revenue / total residential sales, so it is the
#     ALL-IN delivered price, exactly what we want. The old v1 API series id
#     ELEC.PRICE.ME-RES.M maps to this route+facets; v2 has no "series" facet
#     on this endpoint, you select with stateid + sectorid.
#
#   NATURAL GAS, Maine residential monthly delivered price ($/Mcf):
#     route  natural-gas/pri/sum/data/
#     facets series = N3010ME3   (equivalently duoarea = SME, process = PRS)
#     data   value          (units: $ per thousand cubic feet, Mcf)
#     The v1 API series id was NG.N3010ME3.M.
#
if (REFRESH) {
  library(httr2)

  key <- Sys.getenv("EIA_API_KEY")
  stopifnot("EIA_API_KEY is not set" = nzchar(key))

  # -- 1a. Electricity: electricity/retail-sales, ME + RES, monthly price ------
  message("pulling Maine residential electricity (electricity/retail-sales, ME/RES)")

  resp_elec <- request("https://api.eia.gov/v2/electricity/retail-sales/data/") |>
    req_url_query(
      api_key              = key,
      frequency            = "monthly",
      `data[0]`            = "price",
      `facets[stateid][]`  = "ME",
      `facets[sectorid][]` = "RES",
      start                = "2015-01",
      length               = 5000
    ) |>
    req_timeout(60) |>
    req_perform()

  rows_elec <- resp_body_json(resp_elec)$response$data

  # period is "YYYY-MM"; price is cents/kWh, convert to $/kWh. Drop null prices.
  elec_new <- tibble(
    date   = as.Date(paste0(map_chr(rows_elec, "period"), "-01")),
    series = "electricity_me_residential",
    price  = map_dbl(rows_elec, function(r) {
      if (is.null(r$price)) NA_real_ else round(as.numeric(r$price) / 100, 4)
    }),
    unit   = "dollars_per_kwh"
  ) |>
    filter(!is.na(price))

  # -- 1b. Natural gas: natural-gas/pri/sum, series N3010ME3, monthly value ----
  message("pulling Maine residential natural gas (natural-gas/pri/sum, N3010ME3)")

  resp_gas <- request("https://api.eia.gov/v2/natural-gas/pri/sum/data/") |>
    req_url_query(
      api_key            = key,
      frequency          = "monthly",
      `data[0]`          = "value",
      `facets[series][]` = "N3010ME3",
      start              = "2015-01",
      length             = 5000
    ) |>
    req_timeout(60) |>
    req_perform()

  rows_gas <- resp_body_json(resp_gas)$response$data

  # value is $/Mcf. Null in low-volume months that EIA withheld; drop them.
  gas_new <- tibble(
    date   = as.Date(paste0(map_chr(rows_gas, "period"), "-01")),
    series = "natural_gas_me_residential",
    price  = map_dbl(rows_gas, function(r) {
      if (is.null(r$value)) NA_real_ else as.numeric(r$value)
    }),
    unit   = "dollars_per_mcf"
  ) |>
    filter(!is.na(price))

  # -- 1c. Heating oil: petroleum/pri/wfr, series W_EPD2F_PRS_SME_DPG, weekly --
  # Maine residential No. 2 heating oil, $/gallon, EXCLUDES tax. Surveyed weekly
  # October-March only; one reading a month April-September (see section 4).
  message("pulling Maine residential heating oil (petroleum/pri/wfr, W_EPD2F_PRS_SME_DPG)")

  resp_oil <- request("https://api.eia.gov/v2/petroleum/pri/wfr/data/") |>
    req_url_query(
      api_key            = key,
      frequency          = "weekly",
      `data[0]`          = "value",
      `facets[series][]` = "W_EPD2F_PRS_SME_DPG",
      start              = "1990-01-01",
      length             = 5000
    ) |>
    req_timeout(60) |>
    req_perform()

  rows_oil <- resp_body_json(resp_oil)$response$data

  # value is occasionally null for weeks surveyed but not published; drop them.
  oil_new <- tibble(
    week_ending        = as.Date(map_chr(rows_oil, "period")),
    series             = "heating_oil_me_residential",
    dollars_per_gallon = map_dbl(rows_oil, function(r) {
      if (is.null(r$value)) NA_real_ else as.numeric(r$value)
    })
  ) |>
    filter(!is.na(dollars_per_gallon)) |>
    arrange(week_ending)

  if (file.exists(oil_csv)) {
    old_n <- nrow(read_csv(oil_csv, show_col_types = FALSE))
    message("oil rows: ", old_n, " -> ", nrow(oil_new))
  }

  write_csv(oil_new, oil_csv)
  message("wrote ", nrow(oil_new), " rows to ", oil_csv)

  energy_new <- bind_rows(elec_new, gas_new) |> arrange(series, date)

  if (file.exists(energy_csv)) {
    old_n <- nrow(read_csv(energy_csv, show_col_types = FALSE))
    message("energy rows: ", old_n, " -> ", nrow(energy_new))
  }

  write_csv(energy_new, energy_csv)
  message("wrote ", nrow(energy_new), " rows to ", energy_csv)
}

# ---- 2. Load oil, electricity and gas ---------------------------------------

# Oil: Maine residential heating oil, weekly, $/gallon, EXCLUDES tax.
oil <- read_csv(oil_csv, show_col_types = FALSE) |>
  filter(series == "heating_oil_me_residential") |>
  transmute(date = as.Date(week_ending), dollars_per_gallon)

# Electricity + gas from the committed CSV (or the fresh pull above).
energy <- read_csv(energy_csv, show_col_types = FALSE) |>
  mutate(date = as.Date(date))

elec <- energy |> filter(series == "electricity_me_residential")   # $/kWh
gas  <- energy |> filter(series == "natural_gas_me_residential")   # $/Mcf

message("oil rows: ",  nrow(oil),
        " | elec rows: ", nrow(elec),
        " | gas rows: ",  nrow(gas))

# ---- 3. Convert every fuel to $ per MMBTU of DELIVERED heat ------------------

# Delivered heat per unit = (fuel energy content) x (appliance efficiency or
# COP). Cost per MMBTU = price / (delivered BTU per unit / 1e6). One conversion
# factor per fuel below; each is just price x (1e6 / delivered-BTU-per-unit).

# Oil: price $/gal -> $/MMBTU. delivered BTU/gal = 138500 * 0.85.
oil_factor <- 1e6 / (BTU_PER_GAL_OIL * EFF_OIL_BOILER)
oil_mmbtu <- oil |>
  transmute(date, fuel = "oil", usd_per_mmbtu = dollars_per_gallon * oil_factor)

# Electricity as RESISTANCE: delivered BTU/kWh = 3412 * 1.0.
elec_res_factor <- 1e6 / (BTU_PER_KWH * EFF_ELEC_RESISTANCE)
elec_res_mmbtu <- elec |>
  transmute(date, fuel = "elec_resistance", usd_per_mmbtu = price * elec_res_factor)

# Electricity as HEAT PUMP: delivered BTU/kWh = 3412 * COP. Same electricity
# price, different appliance -- the whole gap between these two lines is the COP.
hp_factor <- 1e6 / (BTU_PER_KWH * COP_HEATPUMP)
hp_mmbtu <- elec |>
  transmute(date, fuel = "heatpump", usd_per_mmbtu = price * hp_factor)

# Natural gas: price $/Mcf -> $/MMBTU. delivered MMBTU/Mcf = 10.37 therms *
# 0.1 MMBTU/therm * 0.95. Equivalently BTU/Mcf = 10.37 * 100000 * 0.95.
gas_factor <- 1e6 / (THERMS_PER_MCF * BTU_PER_THERM * EFF_GAS_CONDENSING)
gas_mmbtu <- gas |>
  transmute(date, fuel = "natural_gas", usd_per_mmbtu = price * gas_factor)

# ---- 4. Assemble the plotting frame, break lines across gaps ----------------

# Gas $/Mcf is meaningless as a heating cost in summer: the fixed customer
# charge is amortised over almost no gas, so June-Sept $/Mcf runs $34-45 and the
# converted $/MMBTU spikes above oil. That is a billing artifact, not the cost
# of heating. Restrict the plotted gas line to the heating season so the figure
# answers the heating question honestly. (The raw summer values stay in the CSV
# and in section 6's note.)
heating_months <- c(10, 11, 12, 1, 2, 3, 4)
gas_mmbtu_heat <- gas_mmbtu |> filter(month(date) %in% heating_months)

delivered <- bind_rows(oil_mmbtu, elec_res_mmbtu, hp_mmbtu, gas_mmbtu_heat) |>
  arrange(fuel, date)

# Break each line wherever consecutive readings are more than max_gap_days
# apart, by inserting a single NA one day before the resumption. Same trick and
# threshold as the oil price plots: oil has the summer survey blackout, and the gas
# heating-season filter opens a similar May-Oct gap that must not be bridged.
max_gap_days <- 70
gap_breaks <- delivered |>
  group_by(fuel) |>
  mutate(gap = as.numeric(date - lag(date))) |>
  filter(!is.na(gap), gap > max_gap_days) |>
  transmute(date = date - 1, fuel = fuel, usd_per_mmbtu = NA_real_) |>
  ungroup()

delivered_plot <- bind_rows(delivered, gap_breaks) |> arrange(fuel, date)
message(nrow(gap_breaks), " line breaks inserted (summer gaps)")

# Order the legend cheapest-to-dearest at current prices: gas, heat pump, oil,
# resistance. Set the factor levels so colours and legend read in that order.
fuel_order <- c("natural_gas", "heatpump", "oil", "elec_resistance")
delivered_plot <- delivered_plot |>
  mutate(fuel = factor(fuel, levels = fuel_order))

# ---- 5. Time-series figure --------------------------------------------------

# Window to 2024 onward, the period where all four series overlap (electricity
# and gas monthly history in the committed CSV starts 2024-25).
x_min <- as.Date("2024-01-01")
x_max <- max(delivered$date)

p_ts <- ggplot(delivered_plot,
               aes(date, usd_per_mmbtu, colour = fuel)) +
  geom_line(linewidth = 0.7, na.rm = TRUE) +
  scale_colour_manual(values = fuel_colors, labels = fuel_labels, name = NULL) +
  scale_y_continuous(labels = scales::label_dollar(accuracy = 1),
                     limits = c(0, NA), expand = expansion(c(0, 0.05))) +
  scale_x_date(date_breaks = "3 months", date_labels = "%b\n%Y") +
  coord_cartesian(xlim = c(x_min, x_max)) +
  labs(
    title    = "Cost of delivered heat by fuel, Maine",
    subtitle = "Dollars per MMBTU of useful heat = retail price / (energy content x efficiency or COP)",
    x        = NULL,
    y        = "dollars per delivered MMBTU",
    caption  = paste0(
      "Oil: EIA Maine residential No.2 (excl. tax), boiler ", EFF_OIL_BOILER,
      ". Electricity: EIA ME residential all-in, resistance vs COP ", COP_HEATPUMP,
      ".\nNatural gas: EIA ME residential, condensing ", EFF_GAS_CONDENSING,
      ", heating-season months only. Nominal dollars."
    )
  ) +
  theme_minimal(base_size = 11) +
  theme(
    legend.position        = "inside",
    legend.position.inside = c(0.02, 0.98),
    legend.justification   = c(0, 1),
    legend.background      = element_blank(),
    panel.grid.minor       = element_blank(),
    panel.grid.major.x     = element_blank(),
    plot.title             = element_text(face = "bold")
  )

ggsave("figs/energy_comparison.png", p_ts, width = 11, height = 5.5, dpi = 150)

# ---- 6. Current-snapshot table: $ per delivered MMBTU -----------------------

# Oil across the snapshot price points, plus the two electricity views and gas
# at the snapshot prices from section 0. This is the table that answers "what is
# cheapest to heat with right now, and where does a heat pump sit against
# $5-7 oil".

snapshot_oil <- tibble(
  fuel   = "Oil boiler",
  detail = paste0("$", format(oil_price_points, nsmall = 2), "/gal @ ",
                  EFF_OIL_BOILER),
  usd_per_mmbtu = oil_price_points * oil_factor
)

snapshot_other <- tribble(
  ~fuel,                 ~detail,                                           ~usd_per_mmbtu,
  "Natural gas",         paste0("$", gas_price_snapshot_mcf, "/Mcf @ ", EFF_GAS_CONDENSING, " (condensing)"),
                                                                            gas_price_snapshot_mcf * gas_factor,
  "Natural gas",         paste0("$", gas_price_snapshot_mcf, "/Mcf @ ", EFF_GAS_STANDARD, " (standard)"),
                                                                            gas_price_snapshot_mcf * (1e6 / (THERMS_PER_MCF * BTU_PER_THERM * EFF_GAS_STANDARD)),
  "Heat pump",           paste0("$", elec_price_snapshot, "/kWh @ COP ", COP_HEATPUMP_SHLDR, " (shoulder)"),
                                                                            elec_price_snapshot * (1e6 / (BTU_PER_KWH * COP_HEATPUMP_SHLDR)),
  "Heat pump",           paste0("$", elec_price_snapshot, "/kWh @ COP ", COP_HEATPUMP, " (seasonal)"),
                                                                            elec_price_snapshot * hp_factor,
  "Heat pump",           paste0("$", elec_price_snapshot, "/kWh @ COP ", COP_HEATPUMP_COLD, " (deep cold)"),
                                                                            elec_price_snapshot * (1e6 / (BTU_PER_KWH * COP_HEATPUMP_COLD)),
  "Electric resistance", paste0("$", elec_price_snapshot, "/kWh @ 1.0"),
                                                                            elec_price_snapshot * elec_res_factor
)

snapshot <- bind_rows(snapshot_other, snapshot_oil) |>
  arrange(usd_per_mmbtu) |>
  mutate(usd_per_mmbtu = round(usd_per_mmbtu, 1))

cat("\n==== $ per DELIVERED MMBTU, current Maine prices ====\n")
print(snapshot, n = Inf)

# ---- 7. Second view: $ per equivalent gallon of oil -------------------------

# Same physics, framed for the oil-buyer's intuition: what does it cost each
# alternative to deliver the heat of ONE gallon of oil burned at 0.85? If a heat
# pump delivers an oil-gallon's worth of heat for ~$4 while oil is $5.50-7.00,
# that is the number that makes a heat pump pay.
delivered_btu_per_oil_gal <- BTU_PER_GAL_OIL * EFF_OIL_BOILER   # ~117,725

equiv_gallon <- snapshot |>
  mutate(usd_per_equiv_oil_gal = round(usd_per_mmbtu * delivered_btu_per_oil_gal / 1e6, 2)) |>
  select(fuel, detail, usd_per_equiv_oil_gal)

cat("\n==== $ to deliver the heat of ONE 0.85-efficiency oil gallon ====\n")
print(equiv_gallon, n = Inf)

# ---- 8. Bottom line (printed) -----------------------------------------------

cheapest <- snapshot |> slice_min(usd_per_mmbtu, n = 1)
hp_line  <- snapshot |> filter(str_detect(detail, "seasonal"))
oil_mid  <- snapshot |> filter(str_detect(detail, "6.00"))

cat("\n---- takeaway ----\n")
cat("Cheapest delivered heat right now: ", cheapest$fuel, " (",
    cheapest$detail, ") at $", cheapest$usd_per_mmbtu, "/MMBTU.\n", sep = "")
cat("Heat pump seasonal:  $", hp_line$usd_per_mmbtu,
    "/MMBTU  vs  oil @ $6.00: $", oil_mid$usd_per_mmbtu, "/MMBTU.\n", sep = "")
cat("Resistance electric is the most expensive option at these prices.\n")
cat("Natural gas service covers only part of Maine -- check the address.\n")
