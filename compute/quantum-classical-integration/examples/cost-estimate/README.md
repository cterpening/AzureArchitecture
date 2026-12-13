# Cost estimate for `compute/quantum-classical-integration`

**Partial · Example usage only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.39 | $11.76 | $141.10 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azapi_resource.storage`](../../terraform/main.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azapi_resource.storage`](../../terraform/main.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_log_analytics_workspace.this`](../../terraform/main.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azapi_resource.storage` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_log_analytics_workspace.this` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_role_assignment.workspace_storage`](../../terraform/main.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azapi_resource.storage`](../../terraform/main.tf)
- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.workspace`](../../terraform/main.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.this`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
