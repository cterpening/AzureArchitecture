# Cost estimate for `compute/aks-baseline/firewall-egress`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $39.34 | $1,196.47 | $14,357.64 |
| Including example usage | $39.79 | $1,210.31 | $14,523.72 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_public_ip.firewall`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_firewall.hub`](../../terraform/main.tf) | eastus2 | Capacity · Standard Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |
| [`azurerm_kubernetes_cluster.private`](../../terraform/main.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_virtual_network_peering.hub_to_spoke` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.spoke_to_hub` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_public_ip.firewall` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_firewall.hub` — Assume 730 total provisioned hours. Standard Azure Firewall deployment in a virtual network. Fixed fee only.
- `azurerm_kubernetes_cluster.private` — Linux compute for 1,460 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_VirtualNetwork` — `EgressGB`, `IngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $39.34 | $1,196.48 | $14,357.76 |
| M (1×) | $39.79 | $1,210.31 | $14,523.72 |
| L (4×) | $42.52 | $1,293.23 | $15,518.76 |
| XL (10×) | $47.97 | $1,459.07 | $17,508.84 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm remote regions and price matching traffic at each remote end. [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/main.tf), [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/main.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.firewall`](../../terraform/main.tf)
- Check Firewall Manager policy charges across attached firewalls. [`azurerm_firewall_policy.egress`](../../terraform/main.tf)
- Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth. [`azurerm_firewall.hub`](../../terraform/main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.private`](../../terraform/main.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.private`](../../terraform/main.tf)
- Check the AKS outbound route, load balancer rules, processed GB and public IPs. Include only charges outside any separately priced NAT gateway or firewall. [`azurerm_kubernetes_cluster.private`](../../terraform/main.tf)
- Check AKS ingress, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.private`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
