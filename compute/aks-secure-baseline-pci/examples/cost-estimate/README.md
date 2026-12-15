# Cost estimate for `compute/aks-secure-baseline-pci`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $50.34 | $1,531.13 | $18,373.59 |
| Including example usage | $50.72 | $1,542.66 | $18,511.95 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.main`](../../terraform/acr.tf) | eastus | Capacity · Premium Registry Unit (1/Day) · 30.416667 × $1.6666 | $1.67 | $50.69 | $608.31 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf) | eastus | Capacity · D4s v3 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks.tf) | eastus | Capacity · D4s v3 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_public_ip.firewall`](../../terraform/networking.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_public_ip.firewall_mgmt`](../../terraform/networking.tf) | eastus | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_firewall.main`](../../terraform/networking.tf) | eastus | Capacity · Standard Deployment (1 Hour) · 730 × $1.25 | $30.00 | $912.50 | $10,950.00 |

## Quantity assumptions

- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_kubernetes_cluster.main` — Linux compute for 1,460 total instance-hours. AKS default pool at minimum capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster_node_pool.user` — Linux compute for 1,460 total instance-hours. AKS additional pool at minimum capacity. Nodes are separate from cluster management.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_public_ip.firewall` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_public_ip.firewall_mgmt` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_firewall.main` — Assume 730 total provisioned hours. Standard Azure Firewall deployment in a virtual network. Fixed fee only.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $50.34 | $1,531.14 | $18,373.68 |
| M (1×) | $50.72 | $1,542.66 | $18,511.95 |
| L (4×) | $52.99 | $1,611.75 | $19,341.03 |
| XL (10×) | $57.53 | $1,749.93 | $20,999.19 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.main`](../../terraform/acr.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf), [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks.tf)
- Replace the AKS default pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Check the AKS outbound route, load balancer rules, processed GB and public IPs. Include only charges outside any separately priced NAT gateway or firewall. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Check AKS ingress, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Replace the AKS additional pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster_node_pool.user`](../../terraform/aks.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.firewall`](../../terraform/networking.tf), [`azurerm_public_ip.firewall_mgmt`](../../terraform/networking.tf)
- Check Firewall Manager policy charges across attached firewalls. [`azurerm_firewall_policy.main`](../../terraform/networking.tf)
- Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth. [`azurerm_firewall.main`](../../terraform/networking.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
