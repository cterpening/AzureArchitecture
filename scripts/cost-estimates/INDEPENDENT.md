# Reconcile published costs without an Azure subscription

The [public arithmetic tests](test_independent_prices.py) calculate all four sizes from each checked-in inventory and its USD rate snapshot. This is a second calculation of the **priced portion** of an estimate. A match cannot establish an omitted charge, a customer's actual usage or eligibility for an allowance.

Use the [public test environment](AUTOMATION.md#reproduce-a-run). From the repository root, run the following command.

```sh
python -m unittest discover -s scripts/cost-estimates -p "test_independent_prices.py" -v
```

## What the test compares

The December 14, 2026 review covers 336 deployments. The 313 partial estimates contain 1,191 inventory rows across 113 service IDs. Across four sizes that gives 4,764 row calculations, 5,412 meter lines and 3,756 daily, monthly and annual amounts. The 23 blocked deployments keep all 276 amount fields blank.

- **All sizes.** [Inventory quantities](SIZING.md) drive the charges for S, M, L and XL. The test compares the resulting daily, monthly and annual amounts with [all scenarios](../../catalog/cost-scenarios.csv). Blocked examples must keep blank amounts. A priced example inside a free tier can legitimately have zero cost.
- **Published details.** At M, the test compares each meter line with the deployment's cost estimate, including repeated resources. It checks the address, capacity or example classification, rate region, meter, units, billed bands and three displayed amounts. API Management Consumption shows only the paid band after its allowance. The [SignalR pilot](../../web/signalr-realtime/examples/cost-estimate/README.md) uses its own rates and a four-line table. Its service labels and displayed amounts are checked separately.
- **Baseline.** The calculated M subtotal and provisioned capacity must also agree with the [comparison catalog](../../catalog/cost-estimates.csv). The pilot's unit-days contribute to capacity and its excess messages contribute to example usage.
- **Shared tiers.** Within one deployment and size, the test checks whether combining repeated usage changes the charge. It checks free tiers across regions for the same product, SKU, meter name and unit, and paid volume breaks within the same regional meter. A difference requires review of the actual billing scope. The check cannot establish how much of a shared allowance other workloads have consumed.
- **Observed charges.** For every [saved calculator comparison](calculator-checks.csv), the test selects the exact resource, size and billing inputs. It sums the unrounded charges for that selection, rounds once to cents, then checks `ComparableUSD`. Where the calculator also supplies an annual amount for the selected charge, the test compares `ComparableAnnualUSD` against twelve times the unrounded subtotal. The calculator product can include additional items outside the selected charges.
- **Reused comparisons.** Every `SameInputs` group in the [coverage report](../../catalog/cost-validation.csv) is priced again with that deployment’s own snapshot. Its rounded subtotal must match the saved comparison, even when the pilot and main catalog share identical inputs. The [discrepancy log](calculator-differences.csv) is checked separately against unrounded retail charges. Neither blocked deployments nor [retail-only groups](BACKLOG.md) qualify as calculator matches. Rounding individual products before adding them can shift the scenario subtotal by a cent.

## How the arithmetic works

[The calculation](independent_prices.py) reuses the repository's sizing rules and [single-meter selectors](profiles.py). It does not call the private estimator or the Azure API. It resolves each published input to a regional, global or zone-based schedule in the [catalog](../../catalog/cost-rates.csv) or [pilot snapshot](../../web/signalr-realtime/examples/cost-estimate/retail.csv). A missing or ambiguous schedule for a nonzero charge fails the check.

Examples of input conversions include instance count times hours, requests divided by 10,000 for API Management and raw model tokens divided by 1,000. The check prices each successive band at its own decimal rate. It sums unrounded amounts before multiplying by 12 for the year and dividing annual cost by 365 for an average day. The catalog rounds half up to cents, retaining six decimals for positive values below half a cent.

For example, the [Fleet Manager deployment](../../compute/aks-fleet-manager/examples/cost-estimate/README.md) includes a [billable Standard AKS hub cluster](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/concepts-choosing-fleet). At 730 hours × $0.10 the management fee is $73.00 in each size. The M example adds $13.80 for 5 billable GB of logs after its assumed allowance. Its $86.80 subtotal excludes the hub node VM, disks and network usage until their inputs are confirmed.

## Compare with the full estimator

The [complete local suite](AUTOMATION.md#reproduce-a-run) also runs a [row-by-row comparison](test_scenario_replay.py). Each resource row at each size must produce the same meter count, pricing locations, names and units. Every band with nonzero usage must have the exact unit price and agree within 0.000000001 billed units. The unrounded monthly cost of every meter and row must agree within $0.000000001 to allow for floating-point serialization. Displayed amounts must still match exactly. The small File Sync and SignalR examples retain zero-cost overage meters when the allowance covers all use.

For a new profile or service, review its selectors, units, conversion factors, region, included quantities and rate bands. Extend the narrow calculations and add an example if necessary. Use the [rate audit](RATE_WATCH.md) to check the snapshots against Azure and the complete local suite to verify integration with the estimator before publishing.
