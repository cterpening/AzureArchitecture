# Cost estimate for `networking/virtual-wan/private-link-dns`

**Partial · Capacity + examples · Zone 1 only**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.02 | $0.50 | $6.00 |
| Including example usage | $0.02 | $0.54 | $6.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_private_dns_zone.blob`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.blob`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |

## Quantity assumptions

- `azurerm_private_dns_zone.blob` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.blob` — Example assumes 100,000 monthly queries per private zone in Zone 1.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.02 | $0.51 | $6.12 |
| M (1×) | $0.02 | $0.54 | $6.48 |
| L (4×) | $0.02 | $0.66 | $7.92 |
| XL (10×) | $0.03 | $0.90 | $10.80 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_resource_group_template_deployment.region`](../../terraform/main.tf), [`azurerm_role_assignment.probe`](../../terraform/probe.tf), [`azurerm_monitor_diagnostic_setting.blob_reads`](../../terraform/probe.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.main`](../../terraform/main.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.blob`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Review any additional regions in the source. Only the listed regional, global or zone meters were priced.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
