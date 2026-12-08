# Maine home energy

What it costs to heat a home in Maine with heating oil, a heat pump or natural gas, put on one scale: dollars per million BTU (MMBTU) of heat that actually reaches the room.

![Cost of delivered heat by fuel, Maine](figs/energy_comparison.png)

The plain retail prices, one panel per unit:

![Retail energy prices, Maine and New England](figs/prices.png)

Prices are from the U.S. Energy Information Administration (EIA), the federal agency that publishes U.S. energy prices. The write-up, assumptions and snapshot tables are in [energy_comparison.md](energy_comparison.md).

## Run

1. Open `maine-home-energy.Rproj` in RStudio (needs the tidyverse; httr2 for refreshing data).
2. Source `R/run_all.R`. It redraws `figs/energy_comparison.png` and `figs/prices.png` from the CSVs in `data/` and prints the snapshot tables.

To pull fresh prices, set `REFRESH <- TRUE` in `R/run_all.R`. That needs a free EIA API key (https://www.eia.gov/opendata/register.php) in `~/.Renviron`:

```
EIA_API_KEY=your_key_here
```

## Contents

| Path | What |
|---|---|
| `R/run_all.R` | Start here. One `REFRESH` switch. |
| `R/energy_comparison_no_resistance.R` | Oil boiler, heat pump, natural gas (default figure) |
| `R/plot_energy_comparison.R` | Same, with the electric resistance line added |
| `R/plot_prices.R` | Retail prices, one panel per unit: heating oil and diesel ($/gal), electricity ($/kWh), natural gas ($/Mcf) |
| `data/heating_oil_weekly.csv` | Maine residential heating oil, $/gal excl. tax, weekly from 1990 |
| `data/energy_prices.csv` | Maine residential electricity (all-in $/kWh) and natural gas ($/Mcf), monthly |
| `data/diesel_weekly.csv` | New England on-highway diesel, $/gal incl. tax, weekly from 2007 |
| `energy_comparison.md` | Method, assumptions, snapshot, caveats |

Data currently runs through 2026-11-30 (heating oil, diesel), 2026-09 (electricity) and 2026-08 (natural gas), refreshed 2026-12-07. All prices nominal.
