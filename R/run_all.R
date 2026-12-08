# ==============================================================================
# Redraw both figures in one pass.
#
# Open maine-home-energy.Rproj in RStudio first (that sets the working
# directory), then source() this file or click Source. It writes
# figs/energy_comparison.png (cost of delivered heat) and figs/prices.png
# (retail prices, one panel per unit) and prints the snapshot tables.
#
# To re-pull the underlying data from the EIA API (U.S. Energy Information
# Administration) instead of using the committed CSVs, set REFRESH <- TRUE
# below. That needs a free key in EIA_API_KEY (~/.Renviron):
# https://www.eia.gov/opendata/register.php
# Without REFRESH the script reads the CSVs in data/ (heating oil through
# 2026-11-30, electricity through 2026-09, gas through 2026-08) and redraws.
# The diesel CSV only exists after the first REFRESH run.
# ==============================================================================

stopifnot(
  "data/heating_oil_weekly.csv not found -- open maine-home-energy.Rproj first" =
    file.exists("data/heating_oil_weekly.csv")
)

# One switch drives every script below. Each does `if (!exists("REFRESH"))`, so
# this value wins when they are source()d from here.
REFRESH <- FALSE

# Two variants write the SAME output file (figs/energy_comparison.png), so
# source only ONE. The "no_resistance" variant drops the electric-resistance
# line so the remaining fuels are not squashed on the y axis; it is the default.
# Swap the comments to switch.
source("R/energy_comparison_no_resistance.R")   # -> figs/energy_comparison.png
# source("R/plot_energy_comparison.R")          # same output, keeps resistance line

# Retail prices, stacked panels. Runs AFTER the energy comparison: on a refresh
# that script rewrites the oil, electricity and gas CSVs this one reads. This one
# pulls diesel itself.
source("R/plot_prices.R")                       # -> figs/prices.png

rm(REFRESH)   # don't leave the switch set in the session for a later standalone run
message("Done. Figures written to figs/energy_comparison.png and figs/prices.png.")
