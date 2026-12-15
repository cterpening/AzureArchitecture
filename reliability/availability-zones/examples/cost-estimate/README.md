# Cost estimate for `reliability/availability-zones`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $20.33 | $618.31 | $7,419.72 |
| Including example usage | $20.78 | $632.11 | $7,585.32 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.lb`](../../terraform/availability-zones.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_linux_virtual_machine_scale_set.main`](../../terraform/availability-zones.tf) | eastus2 | Capacity · D2s v3 (1 Hour) · 2,190 × $0.096 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_redis_cache.main`](../../terraform/availability-zones.tf) | eastus2 | Capacity · P1 Cache Instance (1 Hour) · 1,460 × $0.277 | $13.30 | $404.42 | $4,853.04 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_public_ip.lb` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_linux_virtual_machine_scale_set.main` — Linux compute for 2,190 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_redis_cache.main` — One P1 cache with a primary and one replica per resource. Each node bills 730 hours on the Cache Instance meter.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $20.33 | $618.31 | $7,419.72 |
| M (1×) | $20.78 | $632.11 | $7,585.32 |
| L (4×) | $23.50 | $714.91 | $8,578.92 |
| XL (10×) | $28.95 | $880.51 | $10,566.12 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.lb`](../../terraform/availability-zones.tf)
- Price Load Balancer rules and processed GB, including any outbound rules. [`azurerm_lb.main`](../../terraform/availability-zones.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine_scale_set.main`](../../terraform/availability-zones.tf)
- Replace configured scale set capacity with observed instance-hours after scaling. [`azurerm_linux_virtual_machine_scale_set.main`](../../terraform/availability-zones.tf)
- Verify clustering, extra replicas, migration timeline and transfer. [`azurerm_redis_cache.main`](../../terraform/availability-zones.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
