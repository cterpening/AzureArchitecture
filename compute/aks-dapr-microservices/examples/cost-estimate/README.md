# Cost estimate for `compute/aks-dapr-microservices`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.81 | $450.57 | $5,406.81 |
| Including example usage | $15.28 | $464.90 | $5,578.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.main`](../../terraform/aks-dapr-microservices.tf) | eastus2 | Capacity · Standard Registry Unit (1/Day) · 30.416667 × $0.6666 | $0.67 | $20.28 | $243.31 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/aks-dapr-microservices.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_servicebus_namespace.main`](../../terraform/aks-dapr-microservices.tf) | eastus2 | Capacity · Standard Base Unit (1/Hour) · 730 × $0.013441 | $0.32 | $9.81 | $117.74 |
| [`azurerm_cosmosdb_account.main`](../../terraform/aks-dapr-microservices.tf) | eastus2 | Example · 1M RUs (1M) · 1 × $0.25 | $0.01 | $0.25 | $3.00 |
| [`azurerm_cosmosdb_account.main`](../../terraform/aks-dapr-microservices.tf) | eastus2 | Example · Data Stored (1 GB/Month) · 1 × $0.25 | $0.01 | $0.25 | $3.00 |
| [`azurerm_key_vault.main`](../../terraform/aks-dapr-microservices.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_kubernetes_cluster.main` — Linux compute for 2,190 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_servicebus_namespace.main` — One Standard subscription base charge over 730 hours.
- `azurerm_cosmosdb_account.main` — Example of 200,000 operations at 5 RU and 1 GB stored per account per month.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `DB_CosmosDB` — `ServerlessRUsMillions`, `StorageGB`
- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $14.82 | $450.70 | $5,408.40 |
| M (1×) | $15.28 | $464.90 | $5,578.77 |
| L (4×) | $18.06 | $549.29 | $6,591.45 |
| XL (10×) | $23.61 | $718.07 | $8,616.81 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.main`](../../terraform/aks-dapr-microservices.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/aks-dapr-microservices.tf)
- Replace the AKS default pool baseline with actual autoscaled node-hours. [`azurerm_kubernetes_cluster.main`](../../terraform/aks-dapr-microservices.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/aks-dapr-microservices.tf)
- Check AKS ingress, load balancers, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/aks-dapr-microservices.tf)
- Check existing subscription base charges, brokered connections and messaging operations. [`azurerm_servicebus_namespace.main`](../../terraform/aks-dapr-microservices.tf)
- Use measured RU and storage. Check analytical storage and backup. [`azurerm_cosmosdb_account.main`](../../terraform/aks-dapr-microservices.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/aks-dapr-microservices.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
