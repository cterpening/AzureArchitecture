# Cost estimate for `web/azure-app-service-environment/enterprise-workload`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $65.36 | $1,988.06 | $23,856.72 |
| Including example usage | $65.82 | $2,001.96 | $24,023.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_cosmosdb_account.data`](../../terraform/data.tf) | eastus2 | Capacity · 100 RU/s (1/Hour) · 2,920 × $0.008 | $0.77 | $23.36 | $280.32 |
| [`azurerm_private_dns_zone.cosmos`](../../terraform/data.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.cosmos`](../../terraform/data.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_endpoint.cosmos`](../../terraform/data.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.cosmos`](../../terraform/data.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.cosmos`](../../terraform/data.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_application_gateway.regional`](../../terraform/ingress.tf) | eastus2 | Capacity · Standard Fixed Cost (1/Hour) · 730 × $0.36 | $8.64 | $262.80 | $3,153.60 |
| [`azurerm_application_gateway.regional`](../../terraform/ingress.tf) | eastus2 | Capacity · Standard Capacity Units (1/Hour) · 14,600 × $0.0144 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/ingress.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_public_ip.main["gateway"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.main["firewall"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_firewall.egress`](../../terraform/main.tf) | eastus2 | Capacity · Standard Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |
| [`azurerm_private_dns_zone.ase`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.ase`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_service_plan.main`](../../terraform/main.tf) | eastus2 | Capacity · I1 v2 App (1 Hour) · 1,460 × $0.386 | $18.53 | $563.56 | $6,762.72 |

## Quantity assumptions

- `azurerm_cosmosdb_account.data` — 400 RU/s across explicitly provisioned databases and containers for 730 hours.
- `azurerm_private_dns_zone.cosmos` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.cosmos` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_endpoint.cosmos` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.cosmos` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_application_gateway.regional` — Assume 730 total provisioned hours. WAF v2 fixed fee at the regular rate without discounts.
- `azurerm_application_gateway.regional` — Gateway count × reserved instances × capacity units per instance × hours = 1 × 2 × 10 × 730 = 14,600 capacity-unit hours.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_public_ip.main["gateway"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.main["firewall"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_firewall.egress` — Assume 730 total provisioned hours. Standard Azure Firewall deployment in a virtual network. Fixed fee only.
- `azurerm_private_dns_zone.ase` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.ase` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_service_plan.main` — Plan count × configured workers per plan × hours = 1 × 2 × 730. Apps share capacity.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`
- `Networking_VirtualNetwork` — `PrivateLinkProcessedEgressGB`, `PrivateLinkProcessedIngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $65.36 | $1,988.09 | $23,857.02 |
| M (1×) | $65.82 | $2,001.96 | $24,023.52 |
| L (4×) | $68.55 | $2,085.06 | $25,020.72 |
| XL (10×) | $74.01 | $2,251.26 | $27,015.12 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_private_dns_a_record.ase`](../../terraform/main.tf)
- Add Cosmos transactional and analytical storage, backup and any zone surcharge. [`azurerm_cosmosdb_account.data`](../../terraform/data.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.cosmos`](../../terraform/data.tf), [`azurerm_private_dns_zone.ase`](../../terraform/main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.cosmos`](../../terraform/data.tf)
- Check WAF policy, rule and request charges by gateway SKU. [`azurerm_web_application_firewall_policy.regional`](../../terraform/ingress.tf)
- Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth. [`azurerm_application_gateway.regional`](../../terraform/ingress.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/ingress.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.main["gateway"]`](../../terraform/main.tf), [`azurerm_public_ip.main["firewall"]`](../../terraform/main.tf)
- Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth. [`azurerm_firewall.egress`](../../terraform/main.tf)
- Verify App Service Environment infrastructure charges separately from worker plans. [`azurerm_app_service_environment_v3.main`](../../terraform/main.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
