# Cost estimate for `data/azure-data-factory`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.82 | $24.80 | $297.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_data_factory.main`](../../terraform/azure-data-factory.tf) | eastus2 | Example · Cloud Orchestration Activity Run (1K) · 1 × $1.0 | $0.03 | $1.00 | $12.00 |
| [`azurerm_data_factory.main`](../../terraform/azure-data-factory.tf) | eastus2 | Example · Cloud Data Movement (1 Hour) · 40 × $0.25 | $0.33 | $10.00 | $120.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_data_factory.main` — Example assumes 1,000 activity runs per factory per month on public Azure Integration Runtime.
- `azurerm_data_factory.main` — Example assumes 10 hours of copy activity at four data integration units per factory per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

A factory alone supplies no pipeline schedule. From activity run history, count monthly orchestrations and sum copy duration multiplied by data integration units per run. Separate managed runtime, self-hosted execution and any data flow compute.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Starter_AzureActivities` — `Quantity`
- `Starter_AzureCopy` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.09 | $2.75 | $33.00 |
| M (1×) | $0.82 | $24.80 | $297.60 |
| L (4×) | $4.62 | $140.60 | $1,687.20 |
| XL (10×) | $12.24 | $372.20 | $4,466.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Count activity, trigger and debug runs. For each copy, round billed time up to the minute before multiplying by data integration units. Add other execution time, managed VNet, self-hosted runtime, data flows and external compute separately. [`azurerm_data_factory.main`](../../terraform/azure-data-factory.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
