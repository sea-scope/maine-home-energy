# maine-home-energy

Public repo. Compares the cost of delivered heat in Maine (oil boiler, heat pump, natural gas, electric resistance) in $ per MMBTU, and draws `figs/energy_comparison.png`. `R/plot_prices.R` draws `figs/prices.png`, the raw retail prices (heating oil, diesel, electricity, gas) in stacked panels, one per unit. Method and assumptions: `energy_comparison.md`.

Keep it general: no house address, household consumption, dealer names or personal budgeting in this repo. That material lives in a separate private project.

## Conventions

- R only. Straight-line, sectioned, heavily commented scripts; no function wrappers.
- Don't run the R scripts; the owner runs them from RStudio (`R/run_all.R`). Edit and hand off.
- Repo-relative paths, no `setwd()`; open `maine-home-energy.Rproj`.
- The two `R/*energy_comparison*.R` variants are near-duplicates and write the same figure; keep edits in sync.

## Data gotchas

- EIA = U.S. Energy Information Administration. API v2, key in `EIA_API_KEY` (`~/.Renviron`).
- Heating oil is surveyed weekly Oct-Mar only, one reading a month Apr-Sep; plots break lines across gaps > 70 days, never interpolate.
- Heating oil excludes tax. Electricity must be the all-in retail price, not the supply rate.
- Diesel (New England on-highway) includes tax; heating oil does not. Diesel comes from route `petroleum/pri/gnd`, heating oil from `petroleum/pri/wfr`.
- Gas $/Mcf in summer is inflated by fixed charges over tiny volumes; use heating-season months.
- Nominal dollars throughout.
