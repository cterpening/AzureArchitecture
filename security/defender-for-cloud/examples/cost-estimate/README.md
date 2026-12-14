# Cost estimate for `security/defender-for-cloud`

**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.law` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The subscription enables six Defender plans. Export covered VM and SQL counts, container vCores, storage accounts, vaults and Resource Manager activity. Apply each plan's billing unit and incremental coverage after removing already protected resources.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.00 | $0.00 | $0.00 |
| M (1×) | $0.45 | $13.80 | $165.60 |
| L (4×) | $3.18 | $96.60 | $1,159.20 |
| XL (10×) | $8.62 | $262.20 | $3,146.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Count protected resources and their Defender plans at subscription scope. [`azurerm_security_center_subscription_pricing.defender_vms`](../../terraform/defender-for-cloud.tf), [`azurerm_security_center_subscription_pricing.defender_sql`](../../terraform/defender-for-cloud.tf), [`azurerm_security_center_subscription_pricing.defender_storage`](../../terraform/defender-for-cloud.tf), [`azurerm_security_center_subscription_pricing.defender_containers`](../../terraform/defender-for-cloud.tf), [`azurerm_security_center_subscription_pricing.defender_keyvault`](../../terraform/defender-for-cloud.tf), [`azurerm_security_center_subscription_pricing.defender_arm`](../../terraform/defender-for-cloud.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
