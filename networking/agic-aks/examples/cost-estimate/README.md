# Cost estimate for `networking/agic-aks`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $21.00 | $638.75 | $7,665.00 |
| Including example usage | $21.45 | $652.55 | $7,830.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_public_ip.agw`](../../terraform/agic.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_application_gateway.main`](../../terraform/agic.tf) | eastus2 | Capacity · Standard Fixed Cost (1/Hour) · 730 × $0.36 | $8.64 | $262.80 | $3,153.60 |
| [`azurerm_application_gateway.main`](../../terraform/agic.tf) | eastus2 | Capacity · Standard Capacity Units (1/Hour) · 14,600 × $0.0144 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf) | eastus2 | Capacity · D2s v3 (1 Hour) · 1,460 × $0.096 | $4.61 | $140.16 | $1,681.92 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_public_ip.agw` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_application_gateway.main` — Assume 730 total provisioned hours. WAF v2 fixed fee at the regular rate without discounts.
- `azurerm_application_gateway.main` — Gateway count × reserved instances × capacity units per instance × hours = 1 × 2 × 10 × 730 = 14,600 capacity-unit hours.
- `azurerm_kubernetes_cluster.main` — Linux compute for 1,460 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster.main` — Assume one AKS-managed Standard regional load balancer with one outbound rule per cluster for 730 egress hours.
- `azurerm_kubernetes_cluster.main` — Assume one AKS-managed Standard static public IPv4 address per cluster for 730 egress hours.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $21.00 | $638.75 | $7,665.00 |
| M (1×) | $21.45 | $652.55 | $7,830.60 |
| L (4×) | $24.18 | $735.35 | $8,824.20 |
| XL (10×) | $29.62 | $900.95 | $10,811.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.agw`](../../terraform/agic.tf)
- Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth. [`azurerm_application_gateway.main`](../../terraform/agic.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf)
- Verify the default outbound load balancer and managed IP in the node resource group. Add processed GB and any extra rules above five, addresses or ingress resources. [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf)
- Check AKS ingress, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/agic.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
