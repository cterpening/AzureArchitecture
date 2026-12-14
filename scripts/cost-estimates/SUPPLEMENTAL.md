# Add private vendor or negotiated charges

Use [supplement.py](supplement.py) to review **one deployment at a time**. It reads a
private CSV and an existing estimate offline. It writes a separate JSON report.
The published [comparison](../../catalog/cost-estimates.md), inventories and retail
rates stay unchanged. A supplemental charge cannot certify a complete estimate.

Use Python 3.11 or later from the architecture repository root. The overlay needs
only the standard library. Keep the populated CSV, quote references, replay
artifacts and resulting amounts in a private directory **outside both checkouts**.
Use new output names. The CLI rejects outputs inside this checkout and refuses
to overwrite files. It prints the number of unresolved charges without printing rates.

## Try a hypothetical case

Create a private directory named `../private` and copy the
[empty template](supplemental-template.csv) there as `charges.csv`. For this
example, use the following contents. The two rates are fictitious arithmetic
examples, unrelated to an Azure price or a vendor offer.

```csv
Case,ChargeId,Action,ResourceId,Unit,Quantity,UnitPrice,Period,Currency,ValidFrom,ValidThrough,Source
networking/network-security-module,lab1,Add,lab.appliance,appliance,1,0.01,Hour,USD,2026-12-01,2026-12-31,fictional-lab
networking/network-security-module,lab2,Add,lab.traffic,GB,20,0.10,Month,USD,2026-12-01,2026-12-31,fictional-lab
```

```sh
python scripts/cost-estimates/supplement.py networking/network-security-module ../private/charges.csv --as-of 2026-12-13 --output ../private/lab.json
```

One appliance at $0.01 per hour over 730 hours contributes $7.30 per average
month. The separate 20 GB at $0.10 per GB adds $2.00 per month. The report
shows `knownSubtotalUSD.month` of `"9.30"` and `year` of `"111.60"`.
The [case](../../networking/network-security-module/examples/cost-estimate/README.md)
remains `Blocked`, with `baseUSD` set to `null`. The $9.30 covers only the two
fictional charges. Remove them before using actual evidence.

## Replace a priced item

For a partial case, [replay its inventory](README.md#reproduce-one-inventory).
Use the single-case `rows.json` next to the summary JSON printed by the replay.
For the SignalR pilot, use its own retail catalog and copy the short resource
IDs verbatim. The following commands assume you copied the resulting
`rows.json` into `../private`.

```sh
python scripts/cost-estimates/replay.py web/basic-web-application/examples/cost-estimate/inventory.csv ../private/web.xlsx
```

For a **fictional** $8 monthly quote covering the whole Linux plan, put these
lines in `../private/web-charges.csv`.

```csv
Case,ChargeId,Action,ResourceId,Unit,Quantity,UnitPrice,Period,Currency,ValidFrom,ValidThrough,Source
web/basic-web-application,lab3,Replace,web/basic-web-application/azurerm_service_plan.main,plan,1,8,Month,USD,2026-12-01,2026-12-31,fictional-web
```

```sh
python scripts/cost-estimates/supplement.py web/basic-web-application ../private/web-charges.csv --as-of 2026-12-13 --rows ../private/rows.json --output ../private/web-review.json
```

The report removes the full plan row once before including the quote. Other
rows, including illustrative consumption, retain their original amounts.
Compare `changes[].removedBaseMonth` with the itemized estimate. If a quote
covers only part of a multi-meter row, split and verify the pricing scope
before using this tool. A single negotiated rate cannot replace one tier
inside a progressively priced schedule.

By default, the replay must match the [published case](../../catalog/cost-estimates.csv)
by inventory IDs, labels, services, regions, currency and displayed monthly
subtotal. The script checks the detailed meter arithmetic and uses the
**unrounded** monthly amounts. A rounded subtotal alone cannot authenticate a
replay. Keep the source inventory and price evidence with it.

For an intentionally repriced replay of the same resources, add
`--base-date YYYY-MM-DD` using the actual replay price date. This explicitly
waives the published amount comparison and sets `alternateReplay` to true.
All identity and arithmetic checks still apply. This date is supplied by the
reviewer. The tool never fetches historical rates. For a blocked case, omit
both `--rows` and `--base-date`.

## Fill the template

| Column | Rule |
| --- | --- |
| Case | Exact `Path` in the comparison CSV. Each file covers one deployment. |
| ChargeId | Stable, unique line identifier for reconciliation to the private quote. |
| Action | `Add` for a separate unpriced charge or `Replace` for one complete priced row. |
| ResourceId | For a replacement, copy the exact inventory ID including any numbered suffix. For an addition, use a distinct billing identifier such as `vendor.support`. |
| Unit | Explicit billing unit, such as appliance, user, GB or pack of 1,000 requests. Convert quantities to these units before importing. |
| Quantity | Units per period. For an always-on appliance, enter 1 with `Hour`. For 80 measured appliance-hours in a month, enter 80 with `Month` and the hourly rate. |
| UnitPrice | USD per billing unit for the chosen period. Use the effective negotiated amount after applicable discounts. |
| Period | `Hour`, `Day`, `Month` or `Year`. The annual multipliers are 8,760, 365, 12 and 1 respectively. |
| Currency | `USD` only. No currency conversion. |
| ValidFrom, ValidThrough | Inclusive ISO dates. The `--as-of` date must fall inside each range and on or after the replay price date. |
| Source | Nonempty private reference to a quote, rate card or bill. Keep credentials and personal information out of the file. |

Supply nonnegative decimal numbers without grouping separators or currency
symbols. Use zero only for confirmed zero usage or price. A blank quantity or
rate leaves the charge unresolved, even if the other field is zero.
Replacement requests always remove the targeted retail amount from the
working subtotal. A missing replacement therefore leaves a gap. The original
`baseUSD` remains visible for comparison.

The tool rejects repeated charge IDs, repeated targets and additions that
reuse priced addresses. Review coverage manually for bundles, alternate
names, discounts, taxes and shared allowances. Different identifiers can
still describe the same service. Dates establish applicability on one day.
The day, month and year amounts assume the selected rates continue for a
full year, without prorating expiring contracts or forecasting changes.

`knownSubtotalUSD` includes retained base rows and known additions or
replacements exactly once. A missing subtotal is `null`. The report uses
decimal strings and rounds only for display. Review `missingCharges`,
`changes[].missing`, the case's open items and any illustrative usage before
making a budget decision. The JSON omits source text and unit prices, but
line amounts can reveal private terms. Keep it private.

Run `python scripts/cost-estimates/test_supplement.py` for the synthetic
offline checks.
