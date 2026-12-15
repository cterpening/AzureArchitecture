# Cost estimate for `compute/azure-virtual-desktop`

**Partial · Example usage only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.40 | $12.15 | $145.74 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_key_vault.main`](../../terraform/infrastructure.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_storage_account.main`](../../terraform/infrastructure.tf) | eastus | Example · LRS Data Stored (1 GB/Month) · 10 × $0.06 | $0.02 | $0.60 | $7.20 |
| [`azurerm_storage_account.main`](../../terraform/infrastructure.tf) | eastus | Example · LRS Write Operations (10K) · 1 × $0.015 | $0.000493 | $0.02 | $0.18 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |

## Quantity assumptions

- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_storage_account.main` — Example assumes pay-as-you-go HDD Azure Files, transaction optimized with 10 GiB and 10,000 writes monthly. FileStorage selects the Files v2 meters on this Standard StorageV2 account. Stored data is limited by the share quota.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.01 | $0.16 | $1.94 |
| M (1×) | $0.40 | $12.15 | $145.74 |
| L (4×) | $2.73 | $83.08 | $996.96 |
| XL (10×) | $7.40 | $224.95 | $2,699.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add session host VM hours, user licensing and profile storage. [`azurerm_virtual_desktop_host_pool.main`](../../terraform/avd.tf)
- Verify Spot or licensing terms separately before applying PAYG VM rates. [`azurerm_windows_virtual_machine.session_hosts`](../../terraform/avd.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/infrastructure.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/infrastructure.tf)
- Confirm file tier, stored GB, snapshots and transactions. Quota is a limit. [`azurerm_storage_share.profiles`](../../terraform/infrastructure.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
