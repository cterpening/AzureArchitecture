# Cost estimate for `web/static-web-apps-cdn`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.30 | $9.00 | $108.00 |
| Including example usage | $0.76 | $23.27 | $279.22 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_storage_account.assets`](../../terraform/static-web-apps-cdn.tf) | eastus2 | Example · Hot GRS Data Stored (1 GB/Month) · 10 × $0.0368 | $0.01 | $0.37 | $4.42 |
| [`azurerm_storage_account.assets`](../../terraform/static-web-apps-cdn.tf) | eastus2 | Example · Hot GRS Write Operations (10K) · 1 × $0.1 | $0.003288 | $0.10 | $1.20 |
| [`azurerm_static_web_app.main`](../../terraform/static-web-apps-cdn.tf) | eastus2 | Capacity · Standard App (1/Month) · 1 × $9.0 | $0.30 | $9.00 | $108.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.assets` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_static_web_app.main` — One Standard app-month per deployed site.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.assets`](../../terraform/static-web-apps-cdn.tf)
- Check subscription-level bandwidth and any Static Web Apps Front Door add-on hours. [`azurerm_static_web_app.main`](../../terraform/static-web-apps-cdn.tf)
- Price the CDN offering, edge traffic, requests and origin transfer. [`azurerm_cdn_profile.main`](../../terraform/static-web-apps-cdn.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
