# Cost estimate for `networking/traffic-manager`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.82 | $24.82 | $297.84 |
| Including example usage | $1.27 | $38.62 | $463.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_service_plan.primary`](../../terraform/trafficmanager.tf) | eastus2 | Capacity · B1 (1 Hour) · 730 × $0.017 | $0.41 | $12.41 | $148.92 |
| [`azurerm_service_plan.secondary`](../../terraform/trafficmanager.tf) | westus2 | Capacity · B1 (1 Hour) · 730 × $0.017 | $0.41 | $12.41 | $148.92 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_service_plan.primary` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_service_plan.secondary` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.primary`](../../terraform/trafficmanager.tf), [`azurerm_service_plan.secondary`](../../terraform/trafficmanager.tf)
- Check DNS queries, monitored endpoints and health checks. [`azurerm_traffic_manager_profile.main`](../../terraform/trafficmanager.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
