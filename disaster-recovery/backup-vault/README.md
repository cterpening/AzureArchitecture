# Azure Backup Vault

Pattern #176 — Modern backup vault (Microsoft.DataProtection) for Azure Blobs, Disks, and AKS.

## Overview

Azure Backup Vault is the newer backup infrastructure (distinct from Recovery Services Vault). It supports Azure Blobs, Managed Disks, AKS, and PostgreSQL flexible server backup policies.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Backup Vault | `Microsoft.DataProtection/backupVaults` | Vault |
| Blob Policy | `azurerm_data_protection_backup_policy_blob_storage` | Blob retention |

## References

- [Azure Backup Vault overview](https://learn.microsoft.com/en-us/azure/backup/backup-vault-overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dataprotection-backupvault 1.2.0](https://registry.terraform.io/modules/Azure/avm-res-dataprotection-backupvault/azurerm/1.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
