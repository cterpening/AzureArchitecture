# Cost estimate for `networking/virtual-wan/massive-scale`

**Partial · Capacity + examples · eastus2, westus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $61.34 | $1,865.88 | $22,390.56 |
| Including example usage | $61.80 | $1,879.68 | $22,556.16 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2, westus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/topology.tftest.hcl](../../terraform/tests/topology.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.nat["hub1"]`](../../terraform/inspection.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.nat["hub2"]`](../../terraform/inspection.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.nat["hub3"]`](../../terraform/inspection.tf) | westus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.nat["hub4"]`](../../terraform/inspection.tf) | westus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub1"]`](../../terraform/inspection.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub2"]`](../../terraform/inspection.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub3"]`](../../terraform/inspection.tf) | westus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub4"]`](../../terraform/inspection.tf) | westus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_virtual_hub.hubs["hub1"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_hub.hubs["hub2"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_hub.hubs["hub3"]`](../../terraform/main.tf) | westus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_hub.hubs["hub4"]`](../../terraform/main.tf) | westus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_log_analytics_workspace.network`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_public_ip.nat["hub1"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.nat["hub2"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.nat["hub3"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.nat["hub4"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub1"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub2"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub3"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub4"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_virtual_hub.hubs["hub1"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_hub.hubs["hub2"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_hub.hubs["hub3"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_hub.hubs["hub4"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_log_analytics_workspace.network` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Specify both regions and size four hubs with four ExpressRoute gateways and eight Standard_D4s_v5 inspection VMs. Include eight provider circuits, NAT gateways, load balancers, disks and traffic through each hub.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $61.34 | $1,865.88 | $22,390.56 |
| M (1×) | $61.80 | $1,879.68 | $22,556.16 |
| L (4×) | $64.52 | $1,962.48 | $23,549.76 |
| XL (10×) | $69.96 | $2,128.08 | $25,536.96 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_express_route_connection.circuits`](../../terraform/main.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.nat["hub1"]`](../../terraform/inspection.tf), [`azurerm_public_ip.nat["hub2"]`](../../terraform/inspection.tf), [`azurerm_public_ip.nat["hub3"]`](../../terraform/inspection.tf), [`azurerm_public_ip.nat["hub4"]`](../../terraform/inspection.tf)
- Price NAT Gateway hours and processed GB in both directions. [`azurerm_nat_gateway.security["hub1"]`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security["hub2"]`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security["hub3"]`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security["hub4"]`](../../terraform/inspection.tf)
- Price Load Balancer rules and processed GB, including any outbound rules. [`azurerm_lb.inspection["hub1"]`](../../terraform/inspection.tf), [`azurerm_lb.inspection["hub2"]`](../../terraform/inspection.tf), [`azurerm_lb.inspection["hub3"]`](../../terraform/inspection.tf), [`azurerm_lb.inspection["hub4"]`](../../terraform/inspection.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine_scale_set.inspection["hub1"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub2"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub3"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub4"]`](../../terraform/inspection.tf)
- Replace configured scale set capacity with observed instance-hours after scaling. [`azurerm_linux_virtual_machine_scale_set.inspection["hub1"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub2"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub3"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub4"]`](../../terraform/inspection.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.wan`](../../terraform/main.tf)
- Check hub routing scale units, gateway and connection hours, appliances and monthly routed GB by path. [`azurerm_virtual_hub.hubs["hub1"]`](../../terraform/main.tf), [`azurerm_virtual_hub.hubs["hub2"]`](../../terraform/main.tf), [`azurerm_virtual_hub.hubs["hub3"]`](../../terraform/main.tf), [`azurerm_virtual_hub.hubs["hub4"]`](../../terraform/main.tf)
- Price Virtual WAN ExpressRoute gateway units and connections. [`azurerm_express_route_gateway.hubs["hub1"]`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs["hub2"]`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs["hub3"]`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs["hub4"]`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.network`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
