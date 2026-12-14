# Cost estimate for `networking/virtual-wan/private-link-dns`

**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $96.33 | $2,930.10 | $35,161.20 |
| Including example usage | $96.33 | $2,930.14 | $35,161.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

The [example topology](../../topology.example.json) supplies two regional deployments. For a single region, keep the shared zone once and only that region's resources.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_private_dns_zone.blob`](../../terraform/main.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.blob`](../../terraform/main.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json) | eastus2 | Capacity · Standard Secure Virtual Hub Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |
| [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json) | Zone 1 | Capacity · Private Resolver Inbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json) | Zone 1 | Capacity · Private Resolver Outbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json) | Zone 1 | Capacity · Private Resolver DNS Forwarding Ruleset (1) · 1 × $2.5 | $0.08 | $2.50 | $30.00 |
| [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json) | westus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json) | westus2 | Capacity · Standard Secure Virtual Hub Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |
| [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json) | Zone 1 | Capacity · Private Resolver Inbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json) | Zone 1 | Capacity · Private Resolver Outbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json) | Zone 1 | Capacity · Private Resolver DNS Forwarding Ruleset (1) · 1 × $2.5 | $0.08 | $2.50 | $30.00 |
| [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |

## Quantity assumptions

- `azurerm_private_dns_zone.blob` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.blob` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_resource_group_template_deployment.region["east"]` — One Standard Virtual WAN hub for 730 hours.
- `azurerm_resource_group_template_deployment.region["east"]` — One Standard Azure Firewall in a secured virtual hub for 730 hours.
- `azurerm_resource_group_template_deployment.region["east"]` — One Zone 1 private resolver inbound endpoint for one month.
- `azurerm_resource_group_template_deployment.region["east"]` — One Zone 1 private resolver outbound endpoint for one month.
- `azurerm_resource_group_template_deployment.region["east"]` — One Zone 1 DNS forwarding ruleset for one month.
- `azurerm_resource_group_template_deployment.region["east"]` — One Standard private endpoint for 730 hours at the Global rate.
- `azurerm_resource_group_template_deployment.region["west"]` — One Standard Virtual WAN hub for 730 hours.
- `azurerm_resource_group_template_deployment.region["west"]` — One Standard Azure Firewall in a secured virtual hub for 730 hours.
- `azurerm_resource_group_template_deployment.region["west"]` — One Zone 1 private resolver inbound endpoint for one month.
- `azurerm_resource_group_template_deployment.region["west"]` — One Zone 1 private resolver outbound endpoint for one month.
- `azurerm_resource_group_template_deployment.region["west"]` — One Zone 1 DNS forwarding ruleset for one month.
- `azurerm_resource_group_template_deployment.region["west"]` — One Standard private endpoint for 730 hours at the Global rate.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $96.33 | $2,930.11 | $35,161.32 |
| M (1×) | $96.33 | $2,930.14 | $35,161.68 |
| L (4×) | $96.34 | $2,930.26 | $35,163.12 |
| XL (10×) | $96.35 | $2,930.50 | $35,166.00 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_role_assignment.probe`](../../terraform/probe.tf), [`azurerm_monitor_diagnostic_setting.blob_reads`](../../terraform/probe.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.main`](../../terraform/main.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.blob`](../../terraform/main.tf)
- The two-region topology.example.json supplies one deployment per region. For a single region, retain its resources and the shared DNS zone once. [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json), [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json)
- Add storage, logs, policy charges, firewall and endpoint processing, routed traffic and transfer. [`azurerm_resource_group_template_deployment.region["east"]`](../../regional.json), [`azurerm_resource_group_template_deployment.region["west"]`](../../regional.json)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
