# Azure Backup for Blobs

Pattern #210 — Azure Backup Vault with operational backup policy for Azure Blob Storage.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_data_protection_backup_vault` | Modern Backup Vault |
| `azurerm_data_protection_backup_policy_blob_storage` | 30-day blob backup policy |
| `azurerm_storage_account` | Storage account with versioning |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dataprotection-backupvault 1.2.0](https://registry.terraform.io/modules/Azure/avm-res-dataprotection-backupvault/azurerm/1.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
