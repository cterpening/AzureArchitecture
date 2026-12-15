# Cost estimate for `data/azure-cache-redis`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.13 | $125.56 | $1,506.72 |
| Including example usage | $4.58 | $139.39 | $1,672.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_redis_cache.main`](../../terraform/azure-cache-redis.tf) | eastus2 | Capacity · C1 Cache Instance (1 Hour) · 1,460 × $0.069 | $3.31 | $100.74 | $1,208.88 |
| [`azurerm_service_plan.main`](../../terraform/azure-cache-redis.tf) | eastus2 | Capacity · B2 (1 Hour) · 730 × $0.034 | $0.82 | $24.82 | $297.84 |
| [`azurerm_key_vault.main`](../../terraform/azure-cache-redis.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_redis_cache.main` — One C1 cache with a primary and one replica per resource. Each node bills 730 hours on the Cache Instance meter.
- `azurerm_service_plan.main` — Assume 730 Linux B2 worker-hours per plan. Apps share the plan.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $4.13 | $125.57 | $1,506.81 |
| M (1×) | $4.58 | $139.39 | $1,672.68 |
| L (4×) | $7.31 | $222.28 | $2,667.36 |
| XL (10×) | $12.76 | $388.06 | $4,656.72 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify clustering, extra replicas, migration timeline and transfer. [`azurerm_redis_cache.main`](../../terraform/azure-cache-redis.tf)
- Check worker-hours after scaling, network transfer and storage. [`azurerm_service_plan.main`](../../terraform/azure-cache-redis.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/azure-cache-redis.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
