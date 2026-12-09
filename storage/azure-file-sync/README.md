# Azure File Sync

Pattern #208 — Azure File Sync for cloud tiering and multi-site file synchronization.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_storage_sync` | Storage Sync Service |
| `azurerm_storage_sync_group` | Sync Group |
| `azurerm_storage_sync_cloud_endpoint` | Cloud Endpoint (Azure Files share) |
| `azurerm_storage_account` | Storage account with file share |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Bicep cloud endpoint

The default deployment keeps the original storage account, file share, Storage Sync Service and sync group. To bind the share, deploy the same template to the same resource group with `cloudEndpointMode=prepareIdentity`. This provisions the sync service's system-assigned identity and grants it Storage Account Contributor on the account and Storage File Data Privileged Contributor on the share. The deploying identity needs permission to assign these roles. After RBAC propagation, deploy again with `cloudEndpointMode=enabled`. The checked-in Bicep parameter file selects that second stage. Keep this mode on subsequent deployments. [Managed identity setup](https://learn.microsoft.com/azure/storage/file-sync/file-sync-managed-identities) and [role requirements](https://learn.microsoft.com/troubleshoot/azure/azure-storage/files/file-sync/file-sync-troubleshoot-managed-identities)

A sync group supports one cloud endpoint. When adopting an existing endpoint, verify that its account and share match, then set `cloudEndpointName` to its current name. Before activating service-wide identity authorization, review any other shares, registered servers, agent versions and identity grants in that service. The template grants access to this share for the service identity. Server registration, server endpoints and registered server identities remain deployment-specific. [File Sync deployment guide](https://learn.microsoft.com/azure/storage/file-sync/file-sync-deployment-guide)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageSync/storageSyncServices.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.StorageSync/storageSyncServices.
