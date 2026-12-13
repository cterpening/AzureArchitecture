# Cost estimate for `devops/cicd-pipeline-azure-devops/examples/reviewed-infrastructure`

**Partial · Example usage only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.01 | $0.26 | $3.10 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/plan.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_account.records`](../../terraform/main.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azurerm_storage_account.records`](../../terraform/main.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |

## Quantity assumptions

- `azurerm_storage_account.records` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../../scripts/cost-estimates/README.md)

## What to confirm

- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.records`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
