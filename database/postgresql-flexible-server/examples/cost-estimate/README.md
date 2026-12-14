# Cost estimate for `database/postgresql-flexible-server`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.55 | $16.59 | $199.08 |
| Including example usage | $1.00 | $30.46 | $365.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_key_vault.main`](../../terraform/postgresql-flexible-server.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_private_dns_zone.pg`](../../terraform/postgresql-flexible-server.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.pg`](../../terraform/postgresql-flexible-server.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_postgresql_flexible_server.main`](../../terraform/postgresql-flexible-server.tf) | eastus2 | Capacity · B1MS (1 Hour) · 730 × $0.017 | $0.41 | $12.41 | $148.92 |
| [`azurerm_postgresql_flexible_server.main`](../../terraform/postgresql-flexible-server.tf) | eastus2 | Capacity · Storage Data Stored (1 GB/Month) · 32 × $0.115 | $0.12 | $3.68 | $44.16 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_private_dns_zone.pg` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.pg` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_postgresql_flexible_server.main` — B_Standard_B1ms for 730 hours. Assumed standby count is 0.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.55 | $16.61 | $199.29 |
| M (1×) | $1.00 | $30.46 | $365.52 |
| L (4×) | $3.73 | $113.47 | $1,361.64 |
| XL (10×) | $9.19 | $279.49 | $3,353.88 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/postgresql-flexible-server.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.pg`](../../terraform/postgresql-flexible-server.tf)
- Verify standby count and storage type. Add extra IOPS, backup and paid I/O. [`azurerm_postgresql_flexible_server.main`](../../terraform/postgresql-flexible-server.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
