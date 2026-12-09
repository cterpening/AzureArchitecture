# Azure File Sync

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #208 — Azure File Sync for cloud tiering and multi-site file synchronization.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_storage_sync` | Storage Sync Service |
| `azurerm_storage_sync_group` | Sync Group |
| `azurerm_storage_sync_cloud_endpoint` | Cloud Endpoint (Azure Files share) |
| `azurerm_storage_account` | Storage account with file share |

## Usage

The native Terraform root uses AzureRM 5.16.0. The 50 GiB `share-sync` share uses its parent storage account’s Resource Manager ID. For an existing deployment, back up the current state and review the upgrade plan for `azurerm_storage_share.main`. If the existing share needs importing, use its Azure resource ID ending in `/fileServices/default/shares/share-sync`. Confirm that the plan retains the share and its sync endpoint before applying. [AzureRM file share import format](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/storage_share#import)

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Bicep cloud endpoint

The default deployment keeps the original storage account, file share, Storage Sync Service and sync group. To bind the share, deploy the same template to the same resource group with `cloudEndpointMode=prepareIdentity`. This provisions the sync service's system-assigned identity and grants it Storage Account Contributor on the account and Storage File Data Privileged Contributor on the share. The deploying identity needs permission to assign these roles. After RBAC propagation, deploy again with `cloudEndpointMode=enabled`. The checked-in Bicep parameter file selects that second stage. Keep this mode on subsequent deployments. [Managed identity setup](https://learn.microsoft.com/azure/storage/file-sync/file-sync-managed-identities) and [role requirements](https://learn.microsoft.com/troubleshoot/azure/azure-storage/files/file-sync/file-sync-troubleshoot-managed-identities)

A sync group supports one cloud endpoint. When adopting an existing endpoint, verify that its account and share match, then set `cloudEndpointName` to its current name. Before activating service-wide identity authorization, review any other shares, registered servers, agent versions and identity grants in that service. The template grants access to this share for the service identity. Server registration, server endpoints and registered server identities remain deployment-specific. [File Sync deployment guide](https://learn.microsoft.com/azure/storage/file-sync/file-sync-deployment-guide)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageSync/storageSyncServices.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.StorageSync/storageSyncServices.
