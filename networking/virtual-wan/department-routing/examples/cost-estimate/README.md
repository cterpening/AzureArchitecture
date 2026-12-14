# Cost estimate for `networking/virtual-wan/department-routing`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.01 | $395.66 | $4,747.92 |
| Including example usage | $13.47 | $409.62 | $4,915.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

The [topology](../../topology.json) supplies network and appliance counts.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_virtual_hub.main`](../../terraform/main.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_network_peering.transit["otA-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["otA-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-otA"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-otA"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["otB-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["otB-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-otB"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-otB"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["itA-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["itA-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-itA"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-itA"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["itB-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["itB-to-inspection"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-itB"]`](../../terraform/main.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.transit["inspection-to-itB"]`](../../terraform/main.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_public_ip.outbound["otTransit"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.outbound["itTransit"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_nat_gateway.outbound["otTransit"]`](../../terraform/main.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_nat_gateway.outbound["itTransit"]`](../../terraform/main.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_linux_virtual_machine.appliance["otTransit"]`](../../terraform/main.tf) | eastus2 | Capacity · D2s v5 (1 Hour) · 730 × $0.096 | $2.30 | $70.08 | $840.96 |
| [`azurerm_linux_virtual_machine.appliance["itTransit"]`](../../terraform/main.tf) | eastus2 | Capacity · D2s v5 (1 Hour) · 730 × $0.096 | $2.30 | $70.08 | $840.96 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_virtual_hub.main` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_network_peering.transit["otA-to-inspection"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["inspection-to-otA"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["otB-to-inspection"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["inspection-to-otB"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["itA-to-inspection"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["inspection-to-itA"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["itB-to-inspection"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.transit["inspection-to-itB"]` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_public_ip.outbound["otTransit"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.outbound["itTransit"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_nat_gateway.outbound["otTransit"]` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_nat_gateway.outbound["itTransit"]` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_linux_virtual_machine.appliance["otTransit"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine.appliance["itTransit"]` — Linux compute for 730 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Verify the two D2s_v5 appliances, two public IPs and two NAT gateways against the topology. Add disk charges and NAT processing. Replace peering examples with measured GB and check hub traffic and any enabled ExpressRoute capacity.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_VirtualNetwork` — `EgressGB`, `IngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $13.01 | $395.70 | $4,748.40 |
| M (1×) | $13.47 | $409.62 | $4,915.44 |
| L (4×) | $16.20 | $492.90 | $5,914.80 |
| XL (10×) | $21.68 | $659.46 | $7,913.52 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.main`](../../terraform/main.tf)
- Check hub routing scale units, gateway and connection hours, appliances and monthly routed GB by path. [`azurerm_virtual_hub.main`](../../terraform/main.tf)
- Confirm remote regions and price matching traffic at each remote end. [`azurerm_virtual_network_peering.transit["otA-to-inspection"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["inspection-to-otA"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["otB-to-inspection"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["inspection-to-otB"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["itA-to-inspection"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["inspection-to-itA"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["itB-to-inspection"]`](../../terraform/main.tf), [`azurerm_virtual_network_peering.transit["inspection-to-itB"]`](../../terraform/main.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.outbound["otTransit"]`](../../terraform/main.tf), [`azurerm_public_ip.outbound["itTransit"]`](../../terraform/main.tf)
- Measure outbound and return GB processed. Check bandwidth and public IP costs separately, counting each address only once. [`azurerm_nat_gateway.outbound["otTransit"]`](../../terraform/main.tf), [`azurerm_nat_gateway.outbound["itTransit"]`](../../terraform/main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine.appliance["otTransit"]`](../../terraform/main.tf), [`azurerm_linux_virtual_machine.appliance["itTransit"]`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
