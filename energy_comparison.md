# Oil vs electricity vs natural gas: cost of delivered heat in Maine

Written 2026-09-17, data refreshed 2026-12-07. Puts oil, electricity and
natural gas on one axis so a heat pump can be priced against an oil boiler. Numbers come from
`R/energy_comparison_no_resistance.R` sections 6-8; rerun after each refresh.
Figure: `figs/energy_comparison.png`.

## The unit that makes fuels comparable

$/gallon, $/kWh and $/Mcf are not comparable quantities. A gallon of oil holds
138,500 BTU, a kWh holds 3,412 BTU, and neither reaches the room at 100%. The
comparable unit is **dollars per MMBTU of delivered (useful) heat**:

    $/MMBTU delivered = retail price / (energy content x efficiency or COP)

A heat pump is the reason this matters. It does not burn the electricity, it
moves heat, so its "efficiency" (the seasonal COP) is greater than one. That is
the whole story.

## Data sources

All price data is from the U.S. Energy Information Administration (EIA), the
federal agency that publishes U.S. energy prices. Pulled through the EIA v2 API,
verified against the EIA API browser 2026-09-17.

| Fuel | v2 route | Facets / series | Units |
|---|---|---|---|
| Maine residential heating oil | `petroleum/pri/wfr` | `series = W_EPD2F_PRS_SME_DPG` | $/gal, excl. tax |
| Maine residential electricity | `electricity/retail-sales` | `stateid = ME`, `sectorid = RES`, `data = price` | cents/kWh, all-in |
| Maine residential natural gas | `natural-gas/pri/sum` | `series = N3010ME3` (= `duoarea = SME`, `process = PRS`) | $/Mcf |
| New England on-highway diesel (prices figure only) | `petroleum/pri/gnd` | `series = EMD_EPD2D_PTE_R1X_DPG` | $/gal, incl. tax |

- Oil is in `data/heating_oil_weekly.csv`, 1990-10 to 2026-11-30.
- Electricity and gas are in `data/energy_prices.csv`, monthly from 2015-01:
  electricity to 2026-09 (EIA all-in ¢/kWh, converted to $/kWh), natural gas to
  2026-08. EIA withholds some low-volume gas months.
- Diesel is in `data/diesel_weekly.csv`, 2007-01 to 2026-11-30, used only by
  the retail prices figure.
- `REFRESH <- TRUE` in `R/run_all.R` re-pulls all four (diesel through
  `R/plot_prices.R`); last pulled 2026-12-07.
- The old v1 API series IDs map cleanly: electricity `ELEC.PRICE.ME-RES.M`
  becomes the retail-sales route selected by `stateid`+`sectorid` (that endpoint
  has no `series` facet); natural gas `NG.N3010ME3.M` becomes series `N3010ME3`.

**Use the ALL-IN electricity price.** EIA's retail-sales `price` is total
residential revenue over total residential kWh, so it already includes supply,
delivery and fixed charges. Maine all-in has run **~$0.27-0.32/kWh** from July
2025 to September 2026 (September 2026: $0.313). The standard-offer *supply* rate alone
(~$0.11-0.13/kWh) is roughly half of that — using it would make electric heat
look twice as good as it is. The comparison below uses $0.30/kWh all-in.

### Heating oil survey cadence

EIA surveys residential heating oil **weekly only October through March**. April
through September it takes one reading a month. The figure breaks the line
across gaps longer than 70 days rather than interpolating (the threshold exceeds
14 days because the early 1990s were sampled biweekly).

## Retail prices

The plain prices before any efficiency or COP adjustment, from `R/plot_prices.R`.
Each fuel is sold in different units, so each unit gets its own panel on a shared
time axis. Values are not comparable across panels; the delivered-heat figure
(`figs/energy_comparison.png`) is the comparison.

![Retail energy prices, Maine and New England](figs/prices.png)

Heating oil and diesel move together; diesel includes tax and runs above oil.
Electricity has nearly doubled since 2015, from ~$0.16 to ~$0.31/kWh, most of
it since 2022. Gas is shown for heating-season months only.

## Efficiency and COP assumptions

These, not the prices, are the argument. All set as constants at the top of the
R script.

| Fuel path | Assumption | Why |
|---|---|---|
| Oil boiler | seasonal 0.85 | Three-pass cast iron; ~86-87% combustion, dragged down by year-round domestic hot water short-cycling and standby. 0.80 for an older or oversized boiler. |
| Electric resistance | 1.00 | Every kWh becomes room heat. Ceiling for electric cost. |
| Heat pump | seasonal **COP 2.5** | Cold-climate ductless. Runs ~3.0-3.5 in shoulder season, falls to ~2.0 (sometimes below) in deep cold. 2.5 is a conservative Maine seasonal average. |
| Natural gas | condensing **0.95** | A new gas install would be condensing. Standard atmospheric (~0.82) carried as an alternate only. |

Physical constants: oil 138,500 BTU/gal; electricity 3,412 BTU/kWh; gas 100,000
BTU/therm, 10.37 therm/Mcf (~103,700 BTU/CCF).

## Latest readings, $ per delivered MMBTU

| Fuel path | Latest price | Date | $/delivered MMBTU |
|---|---|---|---|
| Natural gas, condensing 0.95 | $17.87/Mcf | Jan 2026 (last heating-season month) | 18.1 |
| Heat pump, COP 2.5 | $0.313/kWh | Sep 2026 | 36.7 |
| Oil boiler 0.85 | $5.25/gal | 2026-11-30 | 44.6 |

Oil opened the 2026-27 season at $5.97 (2026-10-05), peaked at $6.04 the week of
2026-10-26 ($51.3/MMBTU), and has fallen five weeks running to $5.25.

## Snapshot: $ per delivered MMBTU across a price band

Fixed price points set in section 0 of the script, not the latest readings:
electricity $0.30/kWh all-in; gas $18/Mcf (heating-season); oil across a
$4.50-7.00/gal band.

| Fuel path | Price point | $/delivered MMBTU |
|---|---|---|
| Natural gas, condensing 0.95 | $18/Mcf | **18** |
| Natural gas, standard 0.82 | $18/Mcf | 21 |
| Heat pump, COP 3.5 (shoulder) | $0.30/kWh | 25 |
| **Heat pump, COP 2.5 (seasonal)** | $0.30/kWh | **35** |
| Oil boiler 0.85 | $4.50/gal | 38 |
| Oil boiler 0.85 | $5.00/gal | 42 |
| Heat pump, COP 2.0 (deep cold) | $0.30/kWh | 44 |
| Oil boiler 0.85 | $5.50/gal | 47 |
| Oil boiler 0.85 | $6.00/gal | 51 |
| Oil boiler 0.85 | $6.50/gal | 55 |
| Oil boiler 0.85 | $7.00/gal (spike) | 59 |
| Electric resistance 1.0 | $0.30/kWh | 88 |

Same thing framed for the oil buyer — what it costs each alternative to deliver
the heat of **one gallon of oil burned at 0.85** (oil rows equal their own price
by construction):

| Fuel path | $ per equivalent oil-gallon of heat |
|---|---|
| Natural gas, condensing | $2.15 |
| Heat pump, COP 2.5 | $4.14 |
| Heat pump, COP 2.0 (deep cold) | $5.18 |
| Oil | $4.50 - 7.00 |
| Electric resistance | $10.35 |

## Takeaway

**In Maine at the end of November 2026, a cold-climate heat pump at seasonal COP
2.5 (~$37/MMBTU at September's $0.313/kWh) is cheaper than oil ($5.25/gal,
~$45/MMBTU), and is cheaper anywhere in the $5.50-7.00/gal range
($47-59/MMBTU). It roughly ties oil at $4.50-5.00 ($38-42).** Natural gas is
cheapest of all (~$18/MMBTU) where it is available (below). Electric resistance
(~$88) is never competitive and roughly doubles the oil bill.

How it has moved: through 2024-25 Maine oil sat ~$3.30-3.90/gal ($28-33/MMBTU),
close to the heat pump and below it from August 2024 through early 2026. The March 2026 distillate spike to $5.37 flipped it,
and oil has stayed above the heat pump since: $51/MMBTU at the late-October
peak, $45 now. The break-even oil price is ~$4.32/gal at $0.313/kWh (~$4.14 at
$0.30); above it the heat pump wins on delivered-heat cost, below it oil edges
back ahead.

## Caveats

- **Natural gas is not available everywhere.** Only part of Maine has service.
  Confirm the street is on a main before treating gas as an option — the
  ~$18/MMBTU number is moot without a connection, and conversion cost is not
  included here.
- **Gas $/Mcf is a heating-season number only.** EIA residential $/Mcf balloons
  to $34-45 in June-September because the fixed monthly customer charge is spread
  over almost no summer gas. That is a billing artifact, not a heating cost, so
  the figure and the snapshot use heating-season months (~$16-18.5/Mcf); the raw
  summer values stay in `data/energy_prices.csv`.
- COP is a seasonal average. A single cold snap below 0 F can push the marginal
  COP under 2.0, and a boiler is the backup for exactly those hours — this is a
  displacement case (heat pump carries shoulder and mild winter, boiler covers
  deep cold), not a full rip-and-replace.
- All figures **nominal**, not inflation-adjusted. Oil excludes tax.
- EIA's Maine heating oil price is a survey average of delivered residential
  accounts, skewed toward full-service dealers. Cash-on-delivery dealers run
  well below it. Use EIA for direction and history, not for what to pay.
- The figure window starts 2024-01; the CSVs go back further (oil to 1990,
  electricity and gas to 2015).
- No summer oil readings appear for April-September 2026: the weekly series
  carries only the October-March survey, so the line breaks across each summer.

## Rerun checklist

- `REFRESH <- TRUE` in `R/run_all.R`, run, set back. This overwrites
  `data/heating_oil_weekly.csv`, `data/energy_prices.csv` and
  `data/diesel_weekly.csv` with fresh EIA pulls, and redraws both figures.
- Update the snapshot tables here from sections 6-8 output if prices moved.
- Re-check the ~$4.15/gal oil break-even against the current all-in ¢/kWh: it is
  `0.30 / (3412 * COP) * 138500 * 0.85` in $/gal terms, so it moves with both the
  electricity price and the COP assumption.
