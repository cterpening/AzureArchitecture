# Cost estimate for `networking/apim-internal-vnet/protected-api`

**Partial · Capacity + examples · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $21.24 | $646.17 | $7,754.09 |
| Including example usage | $21.70 | $660.07 | $7,920.89 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/boundaries.tftest.hcl](../../terraform/tests/boundaries.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.stamp`](../../terraform/main.tf) | eastus2 | Capacity · P1 v3 App (1 Hour) · 730 × $0.155 | $3.72 | $113.15 | $1,357.80 |
| [`azurerm_api_management.internal`](../../terraform/main.tf) | eastus2 | Capacity · Developer Unit (1 Hour) · 730 × $0.0658 | $1.58 | $48.03 | $576.41 |
| [`azurerm_private_dns_zone.sites`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.sites`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_endpoint.stamp`](../../terraform/main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.stamp`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.stamp`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_dns_zone.apim`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.apim`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_public_ip.gateway`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_application_gateway.regional`](../../terraform/main.tf) | eastus2 | Capacity · Standard Fixed Cost (1/Hour) · 730 × $0.36 | $8.64 | $262.80 | $3,153.60 |
| [`azurerm_application_gateway.regional`](../../terraform/main.tf) | eastus2 | Capacity · Standard Capacity Units (1/Hour) · 14,600 × $0.0144 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_log_analytics_workspace.stamp`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_service_plan.stamp` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_api_management.internal` — Primary API Management capacity at 730 hours per unit.
- `azurerm_private_dns_zone.sites` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.sites` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_endpoint.stamp` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.stamp` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_private_dns_zone.apim` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.apim` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_public_ip.gateway` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_application_gateway.regional` — Assume 730 total provisioned hours. WAF v2 fixed fee at the regular rate without discounts.
- `azurerm_application_gateway.regional` — Gateway count × reserved instances × capacity units per instance × hours = 1 × 2 × 10 × 730 = 14,600 capacity-unit hours.
- `azurerm_log_analytics_workspace.stamp` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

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
| S (0.25×) | $21.24 | $646.20 | $7,754.39 |
| M (1×) | $21.70 | $660.07 | $7,920.89 |
| L (4×) | $24.43 | $743.17 | $8,918.09 |
| XL (10×) | $29.90 | $909.37 | $10,912.49 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_subnet.main`](../../terraform/main.tf), [`azurerm_network_security_group.boundary`](../../terraform/main.tf), [`azurerm_subnet_network_security_group_association.boundary`](../../terraform/main.tf), [`azurerm_api_management_api.scoped`](../../terraform/main.tf), [`azurerm_api_management_api_operation.status`](../../terraform/main.tf), [`azurerm_api_management_api_policy.enforce`](../../terraform/main.tf), [`azurerm_api_management_subscription.scoped`](../../terraform/main.tf)
- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.stamp`](../../terraform/main.tf)
- Check regional replicas, workspace and self-hosted gateways, and data transfer. [`azurerm_api_management.internal`](../../terraform/main.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.sites`](../../terraform/main.tf), [`azurerm_private_dns_zone.apim`](../../terraform/main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.stamp`](../../terraform/main.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.gateway`](../../terraform/main.tf)
- Check WAF policy, rule and request charges by gateway SKU. [`azurerm_web_application_firewall_policy.regional`](../../terraform/main.tf)
- Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth. [`azurerm_application_gateway.regional`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.stamp`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
