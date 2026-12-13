# Azure Storage Lifecycle Management

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

An optional separate archive account supports verified binary mainframe offload, restore over SFTP, and conversion of fixed-length EBCDIC and packed-decimal records. [Archive and replicate mainframe files](examples/mainframe/README.md)

The ledger example loads a complete generation, applies incremental account balances, and checks the record count and exact total before publishing to Blob Storage. [Reconcile mainframe balances](examples/mainframe/README.md#reconcile-an-initial-load-and-incremental-balances)

## Summary
Azure Blob Storage (GRS, StorageV2) with two lifecycle management rules: tiering blobs to Cool after 30 days, Archive after 90 days, and deleting after 365 days; plus a dedicated logs-prefix rule for 180-day deletion.

## Source
[Storage lifecycle management](https://learn.microsoft.com/en-us/azure/storage/blobs/lifecycle-management-overview)

## Category
storage

## Status
✅ implemented

## Architecture Overview
A GRS StorageV2 account has blob versioning and change feed enabled. A management policy defines two rules: a default tiering rule for all block blobs, and a targeted rule deleting files in `logs/` after 180 days.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_storage_account` | GRS StorageV2 with versioning + change feed |
| `azurerm_storage_management_policy` | Two lifecycle rules (tiering + log cleanup) |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd storage/storage-lifecycle-mgmt/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add `container` filters to restrict rules to specific containers
- Reduce tiering thresholds for more aggressive cost optimisation
- Add archive-to-cold-tier rule for rarely accessed data

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py storage/storage-lifecycle-mgmt/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/storage/storage-account/management-policy 0.1.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/storage/storage-account/management-policy/0.1.0/avm/res/storage/storage-account/management-policy).

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 5 mock plans run locally. The workload uses [avm-res-storage-storageaccount 0.11.0](https://registry.terraform.io/modules/Azure/avm-res-storage-storageaccount/azurerm/0.11.0). After initialization, run `python scripts/avm_terraform_plans.py storage/storage-lifecycle-mgmt/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.47 | $14.27 | $171.22 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
