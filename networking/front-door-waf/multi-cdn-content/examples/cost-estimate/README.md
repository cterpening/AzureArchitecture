# Cost estimate for `networking/front-door-waf/multi-cdn-content`

**Partial · Capacity + examples · Global, eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $18.30 | $556.66 | $6,679.92 |
| Including example usage | $18.79 | $571.46 | $6,857.46 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.regional["primary"]`](../../terraform/main.tf) | eastus2 | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_service_plan.regional["secondary"]`](../../terraform/main.tf) | westus2 | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Capacity · Premium Base Fees (1/Month) · 1 × $330.0 | $10.85 | $330.00 | $3,960.00 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Example · Premium Requests (10K) · 10 × $0.015 | $0.004932 | $0.15 | $1.80 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Example · Premium Data Transfer In (1 GB) · 1 × $0.02 | $0.000658 | $0.02 | $0.24 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Example · Premium Data Transfer Out (1 GB) · 10 × $0.0825 | $0.03 | $0.83 | $9.90 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_traffic_manager_external_endpoint.front_door`](../../terraform/main.tf) | Global | Capacity · Azure Endpoint Health Checks (1) · 1 × $0.36 | $0.01 | $0.36 | $4.32 |

## Quantity assumptions

- `azurerm_service_plan.regional["primary"]` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_service_plan.regional["secondary"]` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_cdn_frontdoor_profile.main` — One monthly Premium fee per profile using Zone 1, counted once.
- `azurerm_cdn_frontdoor_profile.main` — Example per profile in Zone 1 assumes 100,000 requests monthly, 1 GB from edge to origin and 10 GB to clients.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_traffic_manager_external_endpoint.front_door` — Always Serve bills basic health checks at the Azure rate for the Front Door target without an HTTPS surcharge.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_FrontDoor` — `DataTransferInGB`, `DataTransferOutGB`, `Requests10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $18.31 | $556.91 | $6,682.91 |
| M (1×) | $18.79 | $571.46 | $6,857.46 |
| L (4×) | $21.61 | $657.24 | $7,886.88 |
| XL (10×) | $27.25 | $828.81 | $9,945.72 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.regional["primary"]`](../../terraform/main.tf), [`azurerm_service_plan.regional["secondary"]`](../../terraform/main.tf)
- Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees. [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Check DNS queries, monitored endpoints, probe protocol and interval. [`azurerm_traffic_manager_profile.content`](../../terraform/main.tf)
- Confirm the Azure target and measure DNS queries separately. [`azurerm_traffic_manager_external_endpoint.front_door`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
