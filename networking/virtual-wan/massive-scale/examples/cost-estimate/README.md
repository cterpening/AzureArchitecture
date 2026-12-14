# Cost estimate for `networking/virtual-wan/massive-scale`

**Partial · Capacity + examples · eastus2, westus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $158.30 | $4,815.08 | $57,780.96 |
| Including example usage | $158.76 | $4,828.88 | $57,946.56 |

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
| [`azurerm_nat_gateway.security["hub1"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_nat_gateway.security["hub2"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_nat_gateway.security["hub3"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_nat_gateway.security["hub4"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_lb.inspection["hub1"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_lb.inspection["hub2"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_lb.inspection["hub3"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_lb.inspection["hub4"]`](../../terraform/inspection.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub1"]`](../../terraform/inspection.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub2"]`](../../terraform/inspection.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub3"]`](../../terraform/inspection.tf) | westus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_linux_virtual_machine_scale_set.inspection["hub4"]`](../../terraform/inspection.tf) | westus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_virtual_hub.hubs["hub1"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_hub.hubs["hub2"]`](../../terraform/main.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_hub.hubs["hub3"]`](../../terraform/main.tf) | westus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_virtual_hub.hubs["hub4"]`](../../terraform/main.tf) | westus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |
| [`azurerm_express_route_gateway.hubs["hub1"]`](../../terraform/main.tf) | eastus2 | Capacity · ExpressRoute Scale Unit (1 Hour) · 1,460 × $0.42 | $20.16 | $613.20 | $7,358.40 |
| [`azurerm_express_route_gateway.hubs["hub2"]`](../../terraform/main.tf) | eastus2 | Capacity · ExpressRoute Scale Unit (1 Hour) · 1,460 × $0.42 | $20.16 | $613.20 | $7,358.40 |
| [`azurerm_express_route_gateway.hubs["hub3"]`](../../terraform/main.tf) | westus2 | Capacity · ExpressRoute Scale Unit (1 Hour) · 1,460 × $0.42 | $20.16 | $613.20 | $7,358.40 |
| [`azurerm_express_route_gateway.hubs["hub4"]`](../../terraform/main.tf) | westus2 | Capacity · ExpressRoute Scale Unit (1 Hour) · 1,460 × $0.42 | $20.16 | $613.20 | $7,358.40 |
| [`azurerm_log_analytics_workspace.network`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_express_route_connection.circuits["hub1-primary"]`](../../terraform/main.tf) | eastus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub1-backup"]`](../../terraform/main.tf) | eastus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub2-primary"]`](../../terraform/main.tf) | eastus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub2-backup"]`](../../terraform/main.tf) | eastus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub3-primary"]`](../../terraform/main.tf) | westus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub3-backup"]`](../../terraform/main.tf) | westus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub4-primary"]`](../../terraform/main.tf) | westus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |
| [`azurerm_express_route_connection.circuits["hub4-backup"]`](../../terraform/main.tf) | westus2 | Capacity · ExpressRoute Connection Unit (1 Hour) · 730 × $0.05 | $1.20 | $36.50 | $438.00 |

## Quantity assumptions

- `azurerm_public_ip.nat["hub1"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.nat["hub2"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.nat["hub3"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.nat["hub4"]` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_nat_gateway.security["hub1"]` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_nat_gateway.security["hub2"]` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_nat_gateway.security["hub3"]` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_nat_gateway.security["hub4"]` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_lb.inspection["hub1"]` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_lb.inspection["hub2"]` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_lb.inspection["hub3"]` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_lb.inspection["hub4"]` — Standard regional Load Balancer for 730 hours, including up to five rules.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub1"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub2"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub3"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_linux_virtual_machine_scale_set.inspection["hub4"]` — Linux compute for 1,460 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_virtual_hub.hubs["hub1"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_hub.hubs["hub2"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_hub.hubs["hub3"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_virtual_hub.hubs["hub4"]` — Standard Virtual WAN hub at 730 hours per hub.
- `azurerm_express_route_gateway.hubs["hub1"]` — Virtual WAN ExpressRoute gateway with 2 scale units for 730 hours.
- `azurerm_express_route_gateway.hubs["hub2"]` — Virtual WAN ExpressRoute gateway with 2 scale units for 730 hours.
- `azurerm_express_route_gateway.hubs["hub3"]` — Virtual WAN ExpressRoute gateway with 2 scale units for 730 hours.
- `azurerm_express_route_gateway.hubs["hub4"]` — Virtual WAN ExpressRoute gateway with 2 scale units for 730 hours.
- `azurerm_log_analytics_workspace.network` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_express_route_connection.circuits["hub1-primary"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub1-backup"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub2-primary"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub2-backup"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub3-primary"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub3-backup"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub4-primary"]` — One active ExpressRoute private peering connection for 730 hours.
- `azurerm_express_route_connection.circuits["hub4-backup"]` — One active ExpressRoute private peering connection for 730 hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The topology includes four hubs, eight inspection VMs, four NAT gateways, four ExpressRoute gateways, eight connections and four load balancers. Confirm the test inputs, then add provider circuits, disks, processed data and transfer by path.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $158.30 | $4,815.08 | $57,780.96 |
| M (1×) | $158.76 | $4,828.88 | $57,946.56 |
| L (4×) | $161.48 | $4,911.68 | $58,940.16 |
| XL (10×) | $166.92 | $5,077.28 | $60,927.36 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.nat["hub1"]`](../../terraform/inspection.tf), [`azurerm_public_ip.nat["hub2"]`](../../terraform/inspection.tf), [`azurerm_public_ip.nat["hub3"]`](../../terraform/inspection.tf), [`azurerm_public_ip.nat["hub4"]`](../../terraform/inspection.tf)
- Measure outbound and return GB processed. Check bandwidth and public IP costs separately, counting each address only once. [`azurerm_nat_gateway.security["hub1"]`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security["hub2"]`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security["hub3"]`](../../terraform/inspection.tf), [`azurerm_nat_gateway.security["hub4"]`](../../terraform/inspection.tf)
- Check processed GB and additional load-balancing or outbound rules above five per balancer. [`azurerm_lb.inspection["hub1"]`](../../terraform/inspection.tf), [`azurerm_lb.inspection["hub2"]`](../../terraform/inspection.tf), [`azurerm_lb.inspection["hub3"]`](../../terraform/inspection.tf), [`azurerm_lb.inspection["hub4"]`](../../terraform/inspection.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_linux_virtual_machine_scale_set.inspection["hub1"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub2"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub3"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub4"]`](../../terraform/inspection.tf)
- Replace configured scale set capacity with observed instance-hours after scaling. [`azurerm_linux_virtual_machine_scale_set.inspection["hub1"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub2"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub3"]`](../../terraform/inspection.tf), [`azurerm_linux_virtual_machine_scale_set.inspection["hub4"]`](../../terraform/inspection.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.wan`](../../terraform/main.tf)
- Check hub routing scale units, gateway and connection hours, appliances and monthly routed GB by path. [`azurerm_virtual_hub.hubs["hub1"]`](../../terraform/main.tf), [`azurerm_virtual_hub.hubs["hub2"]`](../../terraform/main.tf), [`azurerm_virtual_hub.hubs["hub3"]`](../../terraform/main.tf), [`azurerm_virtual_hub.hubs["hub4"]`](../../terraform/main.tf)
- Add external circuits, provider charges and network transfer. Reprice gateway units above five separately. [`azurerm_express_route_gateway.hubs["hub1"]`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs["hub2"]`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs["hub3"]`](../../terraform/main.tf), [`azurerm_express_route_gateway.hubs["hub4"]`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.network`](../../terraform/main.tf)
- Confirm the primary and backup connections at each hub against the deployed circuit inventory. [`azurerm_express_route_connection.circuits["hub1-primary"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub1-backup"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub2-primary"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub2-backup"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub3-primary"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub3-backup"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub4-primary"]`](../../terraform/main.tf), [`azurerm_express_route_connection.circuits["hub4-backup"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
