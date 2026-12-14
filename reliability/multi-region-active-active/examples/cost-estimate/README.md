# Cost estimate for `reliability/multi-region-active-active`

**Partial · Capacity + examples · eastus, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.59 | $261.30 | $3,135.60 |
| Including example usage | $9.00 | $273.74 | $3,284.82 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** The regional resource groups share a name in one subscription. Assign distinct names before deployment. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus, westus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_service_plan.primary`](../../terraform/multi-region-active-active.tf) | eastus | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_service_plan.secondary`](../../terraform/multi-region-active-active.tf) | westus2 | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/multi-region-active-active.tf) | Zone 1 | Capacity · Standard Base Fees (1/Month) · 1 × $35.0 | $1.15 | $35.00 | $420.00 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/multi-region-active-active.tf) | Zone 1 | Example · Standard Requests (10K) · 10 × $0.009 | $0.002959 | $0.09 | $1.08 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/multi-region-active-active.tf) | Zone 1 | Example · Standard Data Transfer In (1 GB) · 1 × $0.02 | $0.000658 | $0.02 | $0.24 |
| [`azurerm_cdn_frontdoor_profile.main`](../../terraform/multi-region-active-active.tf) | Zone 1 | Example · Standard Data Transfer Out (1 GB) · 10 × $0.0825 | $0.03 | $0.83 | $9.90 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_service_plan.primary` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_service_plan.secondary` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_cdn_frontdoor_profile.main` — One monthly Standard fee per profile using Zone 1, counted once.
- `azurerm_cdn_frontdoor_profile.main` — Example per profile in Zone 1 assumes 100,000 requests monthly, 1 GB from edge to origin and 10 GB to clients.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_FrontDoor` — `DataTransferInGB`, `DataTransferOutGB`, `Requests10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $8.60 | $261.53 | $3,138.41 |
| M (1×) | $9.00 | $273.74 | $3,284.82 |
| L (4×) | $11.36 | $345.54 | $4,146.48 |
| XL (10×) | $16.08 | $489.15 | $5,869.80 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.primary`](../../terraform/multi-region-active-active.tf), [`azurerm_service_plan.secondary`](../../terraform/multi-region-active-active.tf)
- Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees. [`azurerm_cdn_frontdoor_profile.main`](../../terraform/multi-region-active-active.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
