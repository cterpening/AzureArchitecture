# Cost estimate for `networking/secure-hybrid-network`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $39.96 | $1,215.45 | $14,585.40 |
| Including example usage | $40.34 | $1,226.95 | $14,723.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.bastion`](../../terraform/bastion.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_bastion_host.main`](../../terraform/bastion.tf) | eastus | Capacity · Basic Gateway (1 Hour) · 730 × $0.19 | $4.56 | $138.70 | $1,664.40 |
| [`azurerm_public_ip.firewall`](../../terraform/firewall.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_firewall.main`](../../terraform/firewall.tf) | eastus | Capacity · Standard Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_public_ip.vpn_gateway`](../../terraform/vpn-gateway.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_virtual_network_gateway.vpn`](../../terraform/vpn-gateway.tf) | eastus | Capacity · VpnGw1AZ (1 Hour) · 730 × $0.21 | $5.04 | $153.30 | $1,839.60 |

## Quantity assumptions

- `azurerm_public_ip.bastion` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_bastion_host.main` — Assume 730 total provisioned hours. Basic Bastion gateway hours only.
- `azurerm_public_ip.firewall` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_firewall.main` — Assume 730 total provisioned hours. Standard Azure Firewall deployment in a virtual network. Fixed fee only.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_public_ip.vpn_gateway` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_virtual_network_gateway.vpn` — Assume 730 total provisioned hours. VpnGw1AZ hours per VPN gateway. Connections are separate.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $39.96 | $1,215.45 | $14,585.40 |
| M (1×) | $40.34 | $1,226.95 | $14,723.40 |
| L (4×) | $42.61 | $1,295.95 | $15,551.40 |
| XL (10×) | $47.14 | $1,433.95 | $17,207.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.bastion`](../../terraform/bastion.tf), [`azurerm_public_ip.firewall`](../../terraform/firewall.tf), [`azurerm_public_ip.vpn_gateway`](../../terraform/vpn-gateway.tf)
- Supply billable outbound transfer and check public IP charges separately. [`azurerm_bastion_host.main`](../../terraform/bastion.tf)
- Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth. [`azurerm_firewall.main`](../../terraform/firewall.tf)
- Check Firewall Manager policy charges across attached firewalls. [`azurerm_firewall_policy.main`](../../terraform/firewall.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check monitored time series, evaluation frequency and notifications. [`azurerm_monitor_metric_alert.vpn_tunnel_down`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.firewall_health`](../../terraform/monitoring.tf), [`azurerm_monitor_metric_alert.snat_port_utilization`](../../terraform/monitoring.tf)
- Add billable site-to-site tunnels, point-to-site connections and outbound transfer. [`azurerm_virtual_network_gateway.vpn`](../../terraform/vpn-gateway.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
