# Reproducing the starter estimates

The [comparison](../../catalog/cost-estimates.md) contains **independent scenarios**. Select one root and review its cost page, including missing inputs, before using its import. Summing different starters can duplicate deployments, dependencies or allowances.

## Snapshot

The [Excel comparison](../../catalog/cost-estimates.xlsx) and [blocked case checklist](../../catalog/cost-blockers.md) are dated copies for review. The publisher refreshes the Markdown comparison and CSV files. Update the workbook and checklist separately when publishing a new snapshot.

- Source configuration comes from [AzureArchitecture at 126c71d](https://github.com/cterpening/AzureArchitecture/tree/126c71dfd05fe42d563845a3075c002aea912602). The [starter catalog](../../catalog/azure-architecture-catalog.yaml) identifies the 279 starters. The [native Terraform audit](../../catalog/terraform-audit.json) adds 57 companion roots. Each root appears once. The template, repeated index titles, Bicep and AVM variants do not create additional deployments.
- The estimator is [AzureCostEstScripts at e0eaa9d](https://github.com/cterpening/AzureCostEstScripts/tree/e0eaa9da2c44371b7ef3d3ebb1193b8ebc104838). Its retail client retrieved public USD consumption prices from the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) with a pricing instant of December 13, 2026 at 18:23 UTC. [Captured rates](../../catalog/cost-rates.csv) include the meter identities and tier thresholds used in this batch. The [SignalR pilot](../../web/signalr-realtime/examples/cost-estimate/README.md) retains its earlier same-day snapshot.
- All 903 rows in the expansion passed preflight and matched rates across 75 service profiles. The pilot adds three rows. An earlier check identified a repeated Event Grid allowance. The final import combines the topic and domain before applying the [monthly free band](https://azure.microsoft.com/en-us/pricing/details/event-grid/). The estimator's raw workbook sums all rows mechanically. Its grand total has no portfolio interpretation.

## How to read a result

**Partial** means at least one charge is priced. The priced capacity column covers only mapped provisioned resources with declared or disclosed scale. The subtotal includes capacity and any illustrative consumption. A row that prices logs alone provides no evidence of the application's compute or data cost. **Blocked** means there is no supported subtotal. Confirm the inputs in the case's review list. Missing charges remain blank throughout. No deployment reached the standard for a complete workload estimate.

[Inventory extraction](inventory.py) reads native HCL without executing Terraform. It resolves known literals, variable defaults, supported locals, selected conditions and bounded loops. A required value can come from the checked-in example variables. Where the region has no default, explicitly labeled test fixtures can supply sample inputs. For child resources without their own location the extractor follows a referenced parent or the only known location. Unresolved counts, locations and unsupported services are review items. A conditional count of zero excludes that declaration. The analysis cannot establish live state, subscription eligibility, drift, hidden templates, externally provisioned capacity or all dynamic HCL expressions.

[Mapping](batch.py) keeps each priced resource address traceable to Terraform. Multiple meters on one address can have distinct row suffixes. Linked workspace ingestion is counted once per starter. Annual costs use 12 average months, and daily costs divide the annual figure by 365. Rounding occurs at display time. Only explicitly listed network traffic, retention and backup quantities are included. Use the [sizing guidance](../../catalog/cost-estimates.md#estimating-usage) to replace the sample quantities.

## Reproduce one inventory

Use Python 3.11 or newer with AzureCostEstScripts and AzureArchitecture checked out side by side. From the architecture repository root, in a disposable environment, install the estimator and parser dependencies.

```sh
python -m pip install -e ../AzureCostEstScripts python-hcl2==7.3.1 PyYAML==6.0.3
python scripts/cost-estimates/replay.py web/basic-web-application/examples/cost-estimate/inventory.csv ../basic-web-cost.xlsx
```

Choose a new output filename. For the SignalR pilot, pass its own `--catalog web/signalr-realtime/examples/cost-estimate/retail.csv`. For an alternate estimate, copy and edit an inventory, retain the matching currency and pricing region and record the sizing basis. The snapshot is limited to the included products and service tiers. A missing match needs an updated catalog or a reviewed mapping.

The 32 `Starter_` profiles in [profiles.py](profiles.py), [disks.py](disks.py) and [infrastructure.py](infrastructure.py) supplement the standard registry in a temporary directory. Use the replay command so the estimator can load them. They match exact services, products, SKUs, meters and units. Their Quantity field counts billing units, except token profiles which take raw tokens. The estimator normalizes those to thousands. The [EP1](https://learn.microsoft.com/en-us/azure/azure-functions/functions-premium-plan) and [WS1](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-pricing) examples use one vCPU and 3.5 GiB per worker. [Firewall deployment](https://azure.microsoft.com/en-us/pricing/details/azure-firewall/), [Application Gateway fixed fees](https://azure.microsoft.com/en-us/pricing/details/application-gateway/) and [private endpoint hours](https://azure.microsoft.com/en-us/pricing/details/private-link/) are separate from variable charges.

## Rebuild the comparison

The following command rewrites the generated pages, marked sections, CSVs and comparison in the current checkout. Use a clean branch and an empty external run directory. It reuses the saved catalog offline. Preserve the original prices separately when trying an alternate catalog. Supply the snapshot date that matches the rates. The pilot stays independent.

```sh
python scripts/cost-estimates/publish.py --estimate --run ../estimate-review --catalog catalog/cost-rates.csv --date 2026-12-13
```

Omit `--estimate` to republish a saved run. The publisher checks matched rate bands against the usage quantities, meter identities, price units and row totals. A rate failure stops publication. Review any starter changes and refresh case-specific guidance before publishing a future snapshot.

Run `python scripts/cost-estimates/test_costs.py` to check the source inventory, shared allowances, rounding, catalog coverage and import preflight offline.
