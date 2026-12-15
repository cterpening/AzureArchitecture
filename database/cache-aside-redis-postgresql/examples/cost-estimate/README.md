# Cost estimate for `database/cache-aside-redis-postgresql`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.70 | $447.09 | $5,365.08 |
| Including example usage | $15.16 | $461.01 | $5,532.12 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.apps`](../../terraform/app.tf) | eastus2 | Capacity · S1 App (1 Hour) · 730 × $0.095 | $2.28 | $69.35 | $832.20 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/app.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_managed_redis.cache`](../../terraform/main.tf) | eastus2 | Capacity · B3 Cache Instance (1 Hour) · 1,460 × $0.065 | $3.12 | $94.90 | $1,138.80 |
| [`azurerm_private_dns_zone.data["postgres"]`](../../terraform/network.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.data["postgres"]`](../../terraform/network.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.data["redis"]`](../../terraform/network.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.data["redis"]`](../../terraform/network.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_endpoint.data["postgres"]`](../../terraform/network.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.data["postgres"]`](../../terraform/network.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.data["postgres"]`](../../terraform/network.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.data["redis"]`](../../terraform/network.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.data["redis"]`](../../terraform/network.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.data["redis"]`](../../terraform/network.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_postgresql_flexible_server.source`](../../terraform/postgres.tf) | eastus2 | Capacity · vCore (1 Hour) · 1,460 × $0.178 | $8.54 | $259.88 | $3,118.56 |
| [`azurerm_postgresql_flexible_server.source`](../../terraform/postgres.tf) | eastus2 | Capacity · Storage Data Stored (1 GB/Month) · 64 × $0.115 | $0.24 | $7.36 | $88.32 |

## Quantity assumptions

- `azurerm_service_plan.apps` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_managed_redis.cache` — Assume two billed B3 nodes for high availability.
- `azurerm_private_dns_zone.data["postgres"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.data["postgres"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.data["redis"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.data["redis"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_endpoint.data["postgres"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.data["postgres"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_private_endpoint.data["redis"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.data["redis"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_postgresql_flexible_server.source` — GP_Standard_D2ds_v5 compute. Servers × vCores per deployment = 2 × 2.
- `azurerm_postgresql_flexible_server.source` — Assume 32 GiB of standard provisioned storage per server for one month. Includes the matching HA standby.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`
- `Networking_VirtualNetwork` — `PrivateLinkProcessedEgressGB`, `PrivateLinkProcessedIngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $14.70 | $447.12 | $5,365.44 |
| M (1×) | $15.16 | $461.01 | $5,532.12 |
| L (4×) | $17.89 | $544.17 | $6,530.04 |
| XL (10×) | $23.36 | $710.49 | $8,525.88 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.apps`](../../terraform/app.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/app.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.redis_user`](../../terraform/app.tf)
- Confirm B3 node count, persistence, replication and bandwidth. [`azurerm_managed_redis.cache`](../../terraform/main.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.data["postgres"]`](../../terraform/network.tf), [`azurerm_private_dns_zone.data["redis"]`](../../terraform/network.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.data["postgres"]`](../../terraform/network.tf), [`azurerm_private_endpoint.data["redis"]`](../../terraform/network.tf)
- Verify the storage tier and growth. Add backup overages, extra IOPS, throughput and replication traffic separately. [`azurerm_postgresql_flexible_server.source`](../../terraform/postgres.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
