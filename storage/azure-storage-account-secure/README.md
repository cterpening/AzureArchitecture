# Azure Storage Account Secure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #209 — Hardened Azure Storage Account with GRS, private networking, versioning, and access key disabled.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_storage_account` | Hardened GRS storage account |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-storage-storageaccount 0.11.0](https://registry.terraform.io/modules/Azure/avm-res-storage-storageaccount/azurerm/0.11.0). After initialization, run `python scripts/avm_terraform_plans.py storage/azure-storage-account-secure/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py storage/azure-storage-account-secure/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/storage/storage-account 0.33.4](https://github.com/Azure/bicep-registry-modules/tree/avm/res/storage/storage-account/0.33.4/avm/res/storage/storage-account). The storage-account variant disables cross-tenant object replication and retains local user support unless the original account sets either property explicitly.

## Forensic evidence collection

The optional custody container stores signed, linked handoff receipts alongside a supplied disk image. An independent reader can verify the original image digest and the last approved receipt. [Deploy and test the custody profile](custody/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.47 | $14.27 | $171.22 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
