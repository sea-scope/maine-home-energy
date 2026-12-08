# Oil vs electricity vs natural gas: cost of delivered heat in Maine

Written 2026-09-17. Puts oil, electricity and natural gas on one axis so a heat
pump can be priced against an oil boiler. Numbers come from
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

- Oil is in `data/heating_oil_weekly.csv`, weekly from 1990-10.
- Electricity and gas are in `data/energy_prices.csv`, hand-entered from EIA and
  re-pullable with `REFRESH <- TRUE`. Electricity monthly 2025-07 to 2026-06
  (EIA all-in ¢/kWh, converted to $/kWh); natural gas monthly 2024-01 to
  2026-06. The `REFRESH` path pulls the full monthly history back to 2015.
- The old v1 API series IDs map cleanly: electricity `ELEC.PRICE.ME-RES.M`
  becomes the retail-sales route selected by `stateid`+`sectorid` (that endpoint
  has no `series` facet); natural gas `NG.N3010ME3.M` becomes series `N3010ME3`.

**Use the ALL-IN electricity price.** EIA's retail-sales `price` is total
residential revenue over total residential kWh, so it already includes supply,
delivery and fixed charges. Maine all-in has run **~$0.28-0.34/kWh** through
2025-26 (June 2026: $0.2959). The standard-offer *supply* rate alone
(~$0.11-0.13/kWh) is roughly half of that — using it would make electric heat
look twice as good as it is. The comparison below uses $0.30/kWh all-in.

### Heating oil survey cadence

EIA surveys residential heating oil **weekly only October through March**. April
through September it takes one reading a month. The figure breaks the line
across gaps longer than 70 days rather than interpolating (the threshold exceeds
14 days because the early 1990s were sampled biweekly).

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

## Snapshot: $ per delivered MMBTU, Maine prices as of September 2026

Electricity $0.30/kWh all-in; gas $18/Mcf (heating-season); oil across a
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

**In Maine in late 2026, a cold-climate heat pump at seasonal COP 2.5
(~$35/MMBTU) is cheaper than oil anywhere in the $5.50-7.00/gal range
($47-59/MMBTU), and roughly ties oil at $4.50-5.00 ($38-42).** It delivers an
oil-gallon's worth of heat for about $4.14. Natural gas is cheapest of all
(~$18/MMBTU) where it is available (below). Electric resistance (~$88) is never
competitive and roughly doubles the oil bill.

How it has moved: through 2024-25 Maine oil sat ~$3.30-3.90/gal ($28-33/MMBTU),
below the heat pump. The March 2026 distillate spike to $5.37 flipped it: at
$45+/MMBTU oil is well above the heat pump, and even the deep-cold COP-2.0 case.
As long as oil stays above ~$4.14/gal the heat pump wins on delivered-heat cost
at $0.30/kWh; below that oil edges back ahead.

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
- Electricity/gas history in the committed CSV is short (2024-25 on). `REFRESH
  <- TRUE` pulls the full EIA monthly history for a longer time series.

## Rerun checklist

- `REFRESH <- TRUE` in `R/run_all.R`, run, set back. This overwrites
  `data/heating_oil_weekly.csv` and `data/energy_prices.csv` with fresh EIA pulls.
- Update the snapshot tables here from sections 6-8 output if prices moved.
- Re-check the ~$4.15/gal oil break-even against the current all-in ¢/kWh: it is
  `0.30 / (3412 * COP) * 138500 * 0.85` in $/gal terms, so it moves with both the
  electricity price and the COP assumption.
