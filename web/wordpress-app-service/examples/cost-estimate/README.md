# Cost estimate for `web/wordpress-app-service`

**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.46 | $257.26 | $3,087.12 |
| Including example usage | $8.46 | $257.38 | $3,088.56 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/wordpress.tftest.hcl](../../terraform/tests/wordpress.tftest.hcl)

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_mysql_flexible_server.site`](../../terraform/main.tf) | eastus | Capacity · vCore (1 Hour) · 1,460 × $0.0855 | $4.10 | $124.83 | $1,497.96 |
| [`azurerm_mysql_flexible_server.site`](../../terraform/main.tf) | eastus | Capacity · Storage Data Stored (1 GB/Month) · 32 × $0.115 | $0.12 | $3.68 | $44.16 |
| [`azurerm_service_plan.site`](../../terraform/main.tf) | eastus | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_private_dns_zone.site["mysql"]`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.site["mysql"]`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.site["app"]`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.site["app"]`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_endpoint.site["mysql"]`](../../terraform/main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.site["mysql"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.site["mysql"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.site["app"]`](../../terraform/main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.site["app"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.site["app"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |

## Quantity assumptions

- `azurerm_mysql_flexible_server.site` — GP_Standard_D2ds_v4 compute. Servers × vCores per deployment = 1 × 2.
- `azurerm_mysql_flexible_server.site` — Assume 32 GiB of standard provisioned storage per server for one month. No standby configured.
- `azurerm_service_plan.site` — Plan count × configured workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_private_dns_zone.site["mysql"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.site["mysql"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.site["app"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.site["app"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_endpoint.site["mysql"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.site["mysql"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_private_endpoint.site["app"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.site["app"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`
- `Networking_VirtualNetwork` — `PrivateLinkProcessedEgressGB`, `PrivateLinkProcessedIngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $8.46 | $257.29 | $3,087.48 |
| M (1×) | $8.46 | $257.38 | $3,088.56 |
| L (4×) | $8.47 | $257.74 | $3,092.88 |
| XL (10×) | $8.50 | $258.46 | $3,101.52 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify the storage tier and growth. Add backup overages, extra IOPS, throughput and replication traffic separately. [`azurerm_mysql_flexible_server.site`](../../terraform/main.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.site`](../../terraform/main.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.site["mysql"]`](../../terraform/main.tf), [`azurerm_private_dns_zone.site["app"]`](../../terraform/main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.site["mysql"]`](../../terraform/main.tf), [`azurerm_private_endpoint.site["app"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
