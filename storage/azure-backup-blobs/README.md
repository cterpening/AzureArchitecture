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
