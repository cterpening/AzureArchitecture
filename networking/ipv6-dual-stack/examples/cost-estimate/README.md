# Cost estimate for `networking/ipv6-dual-stack`

**Partial · Log ingestion only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.38 | $11.50 | $138.00 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Use same-region hub and spoke traffic measurements for both IPv4 and IPv6. Sum monthly GB by direction and map ingress and egress at each peering end once. Add two B2s Debian probe VMs and disks only for enabled lab hours.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.00 | $0.00 | $0.00 |
| M (1×) | $0.38 | $11.50 | $138.00 |
| L (4×) | $2.65 | $80.50 | $966.00 |
| XL (10×) | $7.18 | $218.50 | $2,622.00 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_virtual_network.network`](../../terraform/main.tf), [`azurerm_subnet.workload`](../../terraform/main.tf), [`azurerm_network_security_group.subnet`](../../terraform/main.tf), [`azurerm_subnet_network_security_group_association.workload`](../../terraform/main.tf), [`azurerm_monitor_diagnostic_setting.network`](../../terraform/monitoring.tf), [`azurerm_monitor_diagnostic_setting.security`](../../terraform/monitoring.tf), [`azurerm_network_interface.probe`](../../terraform/probes.tf), [`azurerm_linux_virtual_machine.probe`](../../terraform/probes.tf)
- Confirm both VNet regions and price ingress and egress at each peering end. [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/main.tf), [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
