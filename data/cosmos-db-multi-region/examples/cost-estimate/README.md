# Cost estimate for `data/cosmos-db-multi-region`

**Partial · Capacity + examples · eastus, westus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.14 | $186.88 | $2,242.56 |
| Including example usage | $6.52 | $198.41 | $2,380.92 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_key_vault.main`](../../terraform/cosmos.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_cosmosdb_account.main`](../../terraform/cosmos.tf) | eastus | Capacity · 100 Multi-master RU/s (1/Hour) · 5,840 × $0.016 | $3.07 | $93.44 | $1,121.28 |
| [`azurerm_cosmosdb_account.main`](../../terraform/cosmos.tf) | westus | Capacity · 100 Multi-master RU/s (1/Hour) · 5,840 × $0.016 | $3.07 | $93.44 | $1,121.28 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_cosmosdb_account.main` — 800 RU/s of dedicated container throughput in eastus for 730 hours. Multiple writes.
- `azurerm_cosmosdb_account.main` — 800 RU/s of dedicated container throughput in westus for 730 hours. Multiple writes.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The example provisions 400 RU/s on each of two dedicated containers. Both East US and West US use multi-write pricing. Replace these quantities if the plan switches to shared throughput or autoscale. Measure stored GB, backup overages and replication traffic by region.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $6.14 | $186.89 | $2,242.65 |
| M (1×) | $6.52 | $198.41 | $2,380.92 |
| L (4×) | $8.79 | $267.50 | $3,210.00 |
| XL (10×) | $13.34 | $405.68 | $4,868.16 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/cosmos.tf)
- Add storage, indexes, backup overages and replication traffic for each region. [`azurerm_cosmosdb_account.main`](../../terraform/cosmos.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
