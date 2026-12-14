# Cost estimate for `networking/expressroute-vpn-failover`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.06 | $427.78 | $5,133.36 |
| Including example usage | $14.52 | $441.58 | $5,298.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.er_gateway`](../../terraform/expressroute-vpn-failover.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.vpn_gateway`](../../terraform/expressroute-vpn-failover.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_virtual_network_gateway.expressroute`](../../terraform/expressroute-vpn-failover.tf) | eastus2 | Capacity · ErGw1AZ Gateway (1 Hour) · 730 × $0.361 | $8.66 | $263.53 | $3,162.36 |
| [`azurerm_public_ip.vpn_gateway_aa`](../../terraform/expressroute-vpn-failover.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_virtual_network_gateway.vpn`](../../terraform/expressroute-vpn-failover.tf) | eastus2 | Capacity · VpnGw1AZ (1 Hour) · 730 × $0.21 | $5.04 | $153.30 | $1,839.60 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_public_ip.er_gateway` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.vpn_gateway` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_virtual_network_gateway.expressroute` — Fixed ExpressRoute VNet gateways provisioned for 730 hours each.
- `azurerm_public_ip.vpn_gateway_aa` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_virtual_network_gateway.vpn` — Assume 730 total provisioned hours. VpnGw1AZ hours per VPN gateway. Connections are separate.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $14.06 | $427.78 | $5,133.36 |
| M (1×) | $14.52 | $441.58 | $5,298.96 |
| L (4×) | $17.24 | $524.38 | $6,292.56 |
| XL (10×) | $22.68 | $689.98 | $8,279.76 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.er_gateway`](../../terraform/expressroute-vpn-failover.tf), [`azurerm_public_ip.vpn_gateway`](../../terraform/expressroute-vpn-failover.tf), [`azurerm_public_ip.vpn_gateway_aa`](../../terraform/expressroute-vpn-failover.tf)
- Check circuit fees, provider charges, FastPath and outbound transfer separately. [`azurerm_virtual_network_gateway.expressroute`](../../terraform/expressroute-vpn-failover.tf)
- Add billable site-to-site tunnels, point-to-site connections and outbound transfer. [`azurerm_virtual_network_gateway.vpn`](../../terraform/expressroute-vpn-failover.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
