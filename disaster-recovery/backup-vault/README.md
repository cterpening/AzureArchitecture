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
