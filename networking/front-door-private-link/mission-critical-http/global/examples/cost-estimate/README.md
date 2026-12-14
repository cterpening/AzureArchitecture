# Cost estimate for `networking/front-door-private-link/mission-critical-http/global`

**Partial · Capacity + examples · Zone 1 only**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $10.85 | $330.00 | $3,960.00 |
| Including example usage | $10.88 | $331.00 | $3,971.94 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Capacity · Premium Base Fees (1/Month) · 1 × $330.0 | $10.85 | $330.00 | $3,960.00 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Example · Premium Requests (10K) · 10 × $0.015 | $0.004932 | $0.15 | $1.80 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Example · Premium Data Transfer In (1 GB) · 1 × $0.02 | $0.000658 | $0.02 | $0.24 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf) | Zone 1 | Example · Premium Data Transfer Out (1 GB) · 10 × $0.0825 | $0.03 | $0.83 | $9.90 |

## Quantity assumptions

- `azurerm_cdn_frontdoor_profile.main` — One monthly Premium fee per profile using Zone 1, counted once.
- `azurerm_cdn_frontdoor_profile.main` — Example per profile in Zone 1 assumes 100,000 requests monthly, 1 GB from edge to origin and 10 GB to clients.

[Bulk import](inventory.csv) · [Retail rates](../../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_FrontDoor` — `DataTransferInGB`, `DataTransferOutGB`, `Requests10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $10.86 | $330.25 | $3,962.99 |
| M (1×) | $10.88 | $331.00 | $3,971.94 |
| L (4×) | $10.98 | $333.98 | $4,007.76 |
| XL (10×) | $11.18 | $339.95 | $4,079.40 |

Use the [sizing and traffic guide](../../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_cdn_frontdoor_origin.regional`](../../terraform/main.tf), [`azurerm_traffic_manager_azure_endpoint.gateway`](../../terraform/main.tf)
- Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees. [`azurerm_cdn_frontdoor_profile.main`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Supply the deployment region or resolve the referenced parent location. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Check DNS queries, monitored endpoints, probe protocol and interval. [`azurerm_traffic_manager_profile.dns["global"]`](../../terraform/main.tf), [`azurerm_traffic_manager_profile.dns["regional"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Confirm the actual deployment regions before adding regional charges.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
