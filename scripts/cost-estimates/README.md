# Reproducing the starter estimates

If you have a service list, [create guided Excel input sheets](QUOTES.md#start-with-a-list-of-services) for the matching workloads. The estimator reports missing values by worksheet and cell.

To price a specific workload and get feedback on missing inputs, start with the [workload quote guide](QUOTES.md). Run the [sample request](quote-example.json) offline or verify the selected meters against Azure. The [128 comparisons](../../catalog/cost-workload-quotes.csv) keep existing capacity separate from standalone costs.

The [comparison](../../catalog/cost-estimates.md) contains **independent scenarios**. Select one root and review its cost page, including missing inputs, before using its import. Summing different starters can duplicate deployments, dependencies or allowances.

For the effects of applying checked-in Terraform variable files, see the [example comparisons](EXAMPLES.md) and [all four sizes](../../catalog/cost-terraform-examples.csv).

## Snapshot

Start with the [three offline pilots](pilots/README.md) to check AI token consumption, replication traffic and log ingestion. Their measurements and [retention scenarios](pilots/retention-review.csv) stay separate from the published subtotals.

Use the [Excel comparison](../../catalog/cost-estimates.xlsx) to filter by coverage and region. The [gap checklist](../../catalog/cost-blockers.md) explains what to collect for the 22 blocked cases and the 67 that cover only logs or secrets. The other 247 cases have broader partial estimates. The [usage scenarios](../../catalog/cost-scenarios.csv) show four sizes, with [measurement instructions](SIZING.md) and a [separate import for private charges](SUPPLEMENTAL.md).

- Source configuration comes from [AzureArchitecture at dbabd6f](https://github.com/cterpening/AzureArchitecture/tree/dbabd6f44d9fe77e5e6d981732fe79ca580c6f30). The [starter catalog](../../catalog/azure-architecture-catalog.yaml) identifies the 279 starters. The [native Terraform audit](../../catalog/terraform-audit.json) adds 57 companion roots. Each root appears once. The template, repeated index titles, Bicep and AVM variants do not create additional deployments.
- [AzureCostEstScripts at ff9ef35](https://github.com/cterpening/AzureCostEstScripts/tree/ff9ef3578d7e7c827a6896415014d0763db7e625) priced the corrected inventories using public USD consumption rates effective December 13, 2026. The [catalog](../../catalog/cost-rates.csv) uses the 18:23 UTC snapshot with additional meters and [corrected Redis selections](VALIDATION.md#redis-node-counts) verified on December 14 Eastern and the [ExpressRoute circuit](EXPRESSROUTE.md) verified December 15. The [SignalR pilot](../../web/signalr-realtime/examples/cost-estimate/README.md) retains its earlier same-day snapshot. See the [calculator comparisons and rate checks](VALIDATION.md).
- All 1,193 rows in the expansion passed preflight and matched rates across 115 service profiles. The pilot brings the total to 1,196 rows in 314 partial estimates. The remaining 22 have no priced rows. The import combines Event Grid topics and domains before applying the [monthly free band](https://azure.microsoft.com/en-us/pricing/details/event-grid/). The estimator's raw workbook sums all rows mechanically. Its grand total has no portfolio interpretation.

Start with the [current workload review](WORKLOADS.md) to find the first missing measurement, compare allowance scenarios or replace example log and secret usage offline.

Use the [workload ranges](RANGES.md) to compare demand levels, deployment settings and isolated charges for all 89 incomplete cases in that review. Each [CSV row](../../catalog/cost-workload-ranges.csv) names the source, assumptions, unit and exclusions.

The [pre-deployment guide](EVIDENCE.md) and [evidence plan](evidence-plan.csv) identify which existing measurements, inventories, contracts and settings to use first. Run the [usage](USAGE.md) and [protection](EVIDENCE.md#vm-backup-and-recovery) tools offline for unpriced meters. Their results stay separate from published subtotals.

The [input review](../../catalog/cost-input-review.csv) tracks the original 104 blocked or limited deployments. The [scope review](scope-checks.csv) identifies corrected rows, alternate assumptions and deployment issues. See the [independent calculation](INDEPENDENT.md) for every priced quantity and the [remaining calculator comparisons](BACKLOG.md) for exact inputs. Use [calculator coverage by size](../../catalog/cost-validation.csv) to distinguish observed configurations from retail-only checks.

[Automated regression checks](AUTOMATION.md) compare the inventories with Terraform and verify saved calculator inputs on pull requests and pushes to main. The [rate audit](RATE_WATCH.md) also checks live Azure prices weekly or on demand. Run the full local suite before publishing refreshed estimates.

## How to read a result

**Partial** means at least one charge is priced. The priced capacity column covers only mapped provisioned resources with declared or disclosed scale. The subtotal includes capacity and any illustrative consumption. A row that prices logs alone provides no evidence of the application's compute or data cost. **Blocked** means there is no supported subtotal. Confirm the inputs in the case's review list. Missing charges remain blank throughout. No deployment reached the standard for a complete workload estimate.

[Inventory extraction](inventory.py) reads native HCL without executing Terraform. It resolves known literals, variable defaults, supported locals, selected conditions and bounded loops. A required value can come from the checked-in example variables. Where required settings have no default, explicitly labeled test fixtures can supply sample inputs. Check all 37 cases marked with test inputs before budgeting. The [linked VM tiers](embedded.py) have a dedicated reader for the reviewed ARM template and sample profile. Changes to its expected resource layout trigger a review. For child resources without their own location the extractor follows a referenced parent or the only known location. Unresolved counts, locations and unsupported services are review items. A conditional count of zero excludes that declaration. The analysis cannot establish live state, subscription eligibility, drift, hidden templates, externally provisioned capacity or all dynamic HCL expressions.

[Mapping](batch.py) keeps each priced resource address traceable to Terraform. Multiple meters on one address can have distinct row suffixes. Linked workspace ingestion is counted once per starter. Annual costs use 12 average months, and daily costs divide the annual figure by 365. Rounding occurs at display time. Only explicitly listed network traffic, retention and backup quantities are included. Use the [sizing guidance](SIZING.md) to replace the sample quantities.

## Reproduce one inventory

Use Python 3.11 or newer with AzureCostEstScripts and AzureArchitecture checked out side by side. From the architecture repository root, in a disposable environment, install the estimator and parser dependencies.

```sh
python -m pip install -e ../AzureCostEstScripts python-hcl2==7.3.1 PyYAML==6.0.3
python scripts/cost-estimates/replay.py web/basic-web-application/examples/cost-estimate/inventory.csv ../basic-web-cost.xlsx
```

Choose a new output filename. For the SignalR pilot, pass its own `--catalog web/signalr-realtime/examples/cost-estimate/retail.csv`. For an alternate estimate, copy and edit an inventory, retain the matching currency and pricing region and record the sizing basis. The snapshot is limited to the included products and service tiers. A missing match needs an updated catalog or a reviewed mapping.

Replay uses the published snapshot date at 00:00 UTC for the bundled catalogs. Other catalogs default to the current time. Use `--as-of 2026-12-13` or supply an ISO timestamp to reproduce a historical selection. Refresh rates before forecasting beyond a listed end date.

The 64 `Starter_` profiles in [profiles.py](profiles.py), [disks.py](disks.py), [infrastructure.py](infrastructure.py), [narrow_charges.py](narrow_charges.py), [wan_charges.py](wan_charges.py) and [workloads.py](workloads.py) supplement the standard registry in a temporary directory. Use the replay command so the estimator can load them. They match exact services, products, SKUs, meters and units. Their `Quantity` field counts meter units except for raw tokens and raw Data Factory activity runs, which the estimator converts to thousands. See the [measurement reference](SIZING.md#measurement-reference) for job seconds, copy activity, storage and shared plans. The [EP1](https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan) and [WS1](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-pricing) examples use one vCPU and 3.5 GiB per worker. [Firewall deployment](https://azure.microsoft.com/en-us/pricing/details/azure-firewall/), [Application Gateway fixed fees and minimum capacity](https://azure.microsoft.com/en-us/pricing/details/application-gateway/) and [private endpoint hours](https://azure.microsoft.com/en-us/pricing/details/private-link/) are separate from variable charges.

## Rebuild the comparison

The following command rewrites the generated pages, marked sections, CSVs and comparison in the current checkout. Use a clean branch and an empty external run directory. It reuses the saved catalog offline. Preserve the original prices separately when trying an alternate catalog. Supply the snapshot date that matches the rates. The pilot uses its own rates when verifying the sizing examples. Its original cost page and rate file are maintained separately.

```sh
python scripts/cost-estimates/publish.py --estimate --run ../estimate-review --catalog catalog/cost-rates.csv --date 2026-12-13
python scripts/cost-estimates/calculator_coverage.py
python scripts/cost-estimates/calculator_backlog.py
python scripts/cost-estimates/example_prices.py
```

Omit `--estimate` to republish a saved run. The publisher checks matched rate bands against the usage quantities, meter identities, price units and row totals. A rate failure stops publication. Review any starter changes and refresh case-specific guidance before publishing a future snapshot.

The publisher also builds the gap checklist and S/M/L/XL comparison. It reuses unchanged capacity and checks changed usage rows against their rate schedules. Refresh the Excel comparison from the new baseline CSV separately and verify the counts and links before sharing it. Review the two dated review files whenever a published scope or amount changes. The coverage script requires a fresh calculator observation when its saved inputs change.

Run `python -m unittest discover -s scripts/cost-estimates -p "test*.py"` to check source extraction, meter selection, shared allowances, rounding, sizing, supplemental charges and import preflight offline.
