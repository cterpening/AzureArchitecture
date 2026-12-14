# Cost estimate for `ai-ml/aks-azure-ai-foundry`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $20.10 | $611.33 | $7,335.99 |
| Including example usage | $20.75 | $631.04 | $7,572.47 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_registry.main`](../../terraform/acr.tf) | eastus2 | Capacity · Premium Registry Unit (1/Day) · 30.416667 × $1.6666 | $1.67 | $50.69 | $608.31 |
| [`azurerm_cognitive_deployment.models["gpt-4o"]`](../../terraform/ai-services.tf) | eastus2 | Example · gpt 4o 1120 Inp regnl Tokens (1K) · 1,000 × $0.00275 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.models["gpt-4o"]`](../../terraform/ai-services.tf) | eastus2 | Example · gpt 4o 1120 Outp regnl Tokens (1K) · 250 × $0.011 | $0.09 | $2.75 | $33.00 |
| [`azurerm_cognitive_deployment.models["text-embedding-3-large"]`](../../terraform/ai-services.tf) | eastus2 | Example · text-embedding-3-large-regional Tokens (1K) · 1,000 × $0.000143 | $0.004701 | $0.14 | $1.72 |
| [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_kubernetes_cluster_node_pool.cpu_workers`](../../terraform/aks.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 1,460 × $0.192 | $9.22 | $280.32 | $3,363.84 |
| [`azurerm_key_vault.main`](../../terraform/key-vault.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.main`](../../terraform/storage.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |

## Quantity assumptions

- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_cognitive_deployment.models["gpt-4o"]` — Example for gpt-4o 2024-11-20 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_cognitive_deployment.models["gpt-4o"]` — Example for gpt-4o 2024-11-20 at 250,000 output tokens per deployment monthly.
- `azurerm_cognitive_deployment.models["text-embedding-3-large"]` — Example for text-embedding-3-large 1 at 1,000,000 uncached input tokens per deployment monthly.
- `azurerm_kubernetes_cluster.main` — Linux compute for 1,460 total instance-hours. AKS default pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_kubernetes_cluster_node_pool.cpu_workers` — Linux compute for 1,460 total instance-hours. AKS additional pool at configured capacity. Nodes are separate from cluster management.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Starter_Embedding` — `Quantity`
- `Starter_GPT4oInput` — `Quantity`
- `Starter_GPT4oOutput` — `Quantity`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $20.15 | $612.81 | $7,353.71 |
| M (1×) | $20.75 | $631.04 | $7,572.47 |
| L (4×) | $24.05 | $731.56 | $8,778.73 |
| XL (10×) | $30.66 | $932.60 | $11,191.23 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.main`](../../terraform/acr.tf)
- Check model retirement, regional Standard eligibility, actual token counts, caching and any replacement model pricing. Retail rates alone do not establish availability. [`azurerm_cognitive_deployment.models["gpt-4o"]`](../../terraform/ai-services.tf), [`azurerm_cognitive_deployment.models["text-embedding-3-large"]`](../../terraform/ai-services.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf), [`azurerm_kubernetes_cluster_node_pool.cpu_workers`](../../terraform/aks.tf)
- Free AKS control plane assumed. Verify the tier and any paid support. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Check AKS ingress, load balancers, storage volumes and monitoring usage. [`azurerm_kubernetes_cluster.main`](../../terraform/aks.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/storage.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
