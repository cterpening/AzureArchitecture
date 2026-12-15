# Cost estimate for `ai-ml/aml-batch-inference`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.17 | $5.07 | $60.81 |
| Including example usage | $0.63 | $19.08 | $228.98 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_account.main`](../../terraform/aml-batch-inference.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_container_registry.main`](../../terraform/aml-batch-inference.tf) | eastus2 | Capacity · Basic Registry Unit (1/Day) · 30.416667 × $0.1666 | $0.17 | $5.07 | $60.81 |
| [`azurerm_key_vault.main`](../../terraform/aml-batch-inference.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_storage_account.main` — Example assumes 10 GB of Hot LRS hierarchical data per account accessed through the Data Lake API.
- `azurerm_container_registry.main` — Registry count of 1 for a full month in the primary region.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The batch inference workspace references a hierarchical account for default storage. Confirm a supported flat default account and include its cost alongside the data lake. Measure batch node-hours and output retention separately.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Starter_LakeHotLRS` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.17 | $5.12 | $61.45 |
| M (1×) | $0.63 | $19.08 | $228.98 |
| L (4×) | $3.37 | $102.52 | $1,230.28 |
| XL (10×) | $8.86 | $269.41 | $3,232.89 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Read the expanded `for_each` addresses from the release plan. Check each location and count only billable resources or usage linked to those entries. [`azurerm_storage_container.forecast`](../../terraform/order-forecast.tf), [`azurerm_machine_learning_datastore_datalake_gen2.forecast`](../../terraform/order-forecast.tf), [`azurerm_role_assignment.forecast_compute`](../../terraform/order-forecast.tf)
- Check the API and access tier. Measure average stored GB and add reads, writes, directory operations, SFTP time and transfer separately. [`azurerm_storage_account.main`](../../terraform/aml-batch-inference.tf)
- Add excess registry storage, build tasks, geo-replicas and data transfer. [`azurerm_container_registry.main`](../../terraform/aml-batch-inference.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/aml-batch-inference.tf)
- Measure ML training, inference, storage and registry use. [`azurerm_machine_learning_workspace.main`](../../terraform/aml-batch-inference.tf)
- Add ML node hours by VM size, priority and scaling. [`azurerm_machine_learning_compute_cluster.batch`](../../terraform/aml-batch-inference.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
