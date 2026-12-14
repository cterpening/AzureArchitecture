# Cost estimate for `networking/virtual-wan`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.00 | $182.50 | $2,190.00 |
| Including example usage | $6.45 | $196.30 | $2,355.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_virtual_hub.main`](../../terraform/virtual-wan.tf) | eastus2 | Capacity · Standard Hub Unit (1 Hour) · 730 × $0.25 | $6.00 | $182.50 | $2,190.00 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_virtual_hub.main` — Standard Virtual WAN hub at 730 hours per hub.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Start with one Standard Virtual WAN hub and two spoke connections. Use the VPN gateway's actual scale units, active hours and branch connections. Add routing capacity and processed GB from hub metrics, plus ExpressRoute only if enabled.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $6.00 | $182.50 | $2,190.00 |
| M (1×) | $6.45 | $196.30 | $2,355.60 |
| L (4×) | $9.18 | $279.10 | $3,349.20 |
| XL (10×) | $14.62 | $444.70 | $5,336.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check hub hours, routing capacity, processing and branch traffic. [`azurerm_virtual_wan.main`](../../terraform/virtual-wan.tf)
- Check hub routing scale units, gateway and connection hours, appliances and monthly routed GB by path. [`azurerm_virtual_hub.main`](../../terraform/virtual-wan.tf)
- Price Virtual WAN VPN gateway scale units, connections and data transfer. [`azurerm_vpn_gateway.main`](../../terraform/virtual-wan.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
