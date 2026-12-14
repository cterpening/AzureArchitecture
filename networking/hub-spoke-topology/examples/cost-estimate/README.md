# Cost estimate for `networking/hub-spoke-topology`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.12 | $916.15 | $10,993.80 |
| Including example usage | $30.50 | $927.73 | $11,132.76 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.firewall`](../../terraform/firewall.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_firewall.hub`](../../terraform/firewall.tf) | eastus | Capacity · Standard Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_virtual_network_peering.hub_to_spoke["app1"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.hub_to_spoke["app1"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.hub_to_spoke["app2"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.hub_to_spoke["app2"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub["app1"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub["app1"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub["app2"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub["app2"]`](../../terraform/peering.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |

## Quantity assumptions

- `azurerm_public_ip.firewall` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_firewall.hub` — Assume 730 total provisioned hours. Standard Azure Firewall deployment in a virtual network. Fixed fee only.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_virtual_network_peering.hub_to_spoke["app1"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.hub_to_spoke["app2"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.spoke_to_hub["app1"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.spoke_to_hub["app2"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_VirtualNetwork` — `EgressGB`, `IngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $30.12 | $916.17 | $10,994.04 |
| M (1×) | $30.50 | $927.73 | $11,132.76 |
| L (4×) | $32.78 | $996.97 | $11,963.64 |
| XL (10×) | $37.33 | $1,135.45 | $13,625.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.firewall`](../../terraform/firewall.tf)
- Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth. [`azurerm_firewall.hub`](../../terraform/firewall.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Confirm remote regions and price matching traffic at each remote end. [`azurerm_virtual_network_peering.hub_to_spoke["app1"]`](../../terraform/peering.tf), [`azurerm_virtual_network_peering.hub_to_spoke["app2"]`](../../terraform/peering.tf), [`azurerm_virtual_network_peering.spoke_to_hub["app1"]`](../../terraform/peering.tf), [`azurerm_virtual_network_peering.spoke_to_hub["app2"]`](../../terraform/peering.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
