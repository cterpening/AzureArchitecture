# Cost estimate for `networking/agic-aks/multitenant-gateway`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.58 | $473.77 | $5,685.24 |
| Including example usage | $16.37 | $497.79 | $5,973.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_kubernetes_cluster.main`](../../terraform/main.tf) | eastus2 | Capacity · D4s v5 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_application_load_balancer.main`](../../terraform/main.tf) | eastus2 | Capacity · Standard AGC (1 Hour) · 730 × $0.031 | $0.74 | $22.63 | $271.56 |
| [`azurerm_application_load_balancer.main`](../../terraform/main.tf) | eastus2 | Capacity · Standard Frontend (1 Hour) · 730 × $0.018 | $0.43 | $13.14 | $157.68 |
| [`azurerm_application_load_balancer.main`](../../terraform/main.tf) | eastus2 | Capacity · Standard Association (1 Hour) · 730 × $0.216 | $5.18 | $157.68 | $1,892.16 |
| [`azurerm_application_load_balancer.main`](../../terraform/main.tf) | eastus2 | Example · Standard Capacity Units (1/Hour) · 730 × $0.014 | $0.34 | $10.22 | $122.64 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_kubernetes_cluster.main` — Linux compute for 1,460 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_application_load_balancer.main` — 730 hours per container gateway and each declared frontend and subnet association.
- `azurerm_application_load_balancer.main` — Example assumes one capacity unit per container gateway for 730 hours.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## What to confirm

- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/main.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/main.tf)
- Check AKS ingress, load balancers, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/main.tf)
- Check capacity units, controller-managed frontends, WAF and cluster charges. [`azurerm_application_load_balancer.main`](../../terraform/main.tf)
- Check WAF policy, rule and request charges by gateway SKU. [`azurerm_web_application_firewall_policy.main`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
