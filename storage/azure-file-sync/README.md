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

## Private access for an enterprise file share

Both native templates can put the file share and Storage Sync Service behind private endpoints in an existing subnet. Supply a subnet in the starter's region with at least five free private IPs for the two endpoints, and the IDs of the existing DNS zones linked to the client or resolver VNet. In Azure public cloud these zones are `privatelink.file.core.windows.net` and `privatelink.afs.azure.net`. The endpoint zone groups register the names in those zones. The two endpoints incur Private Link charges. [Microsoft's endpoint configuration](https://learn.microsoft.com/en-us/azure/storage/file-sync/file-sync-networking-endpoints)

The preparation and rollback settings explicitly select the starter's original public-access policy. If the account already has custom firewall or IP rules, incorporate them into the template and review the plan before using either setting.

1. **Prepare the routes.** Supply the network object below with public access restrictions off. For Bicep, use `privateNetwork` with `subnetId`, `fileZoneId`, `syncZoneId` and `restrictPublicAccess`. The network option works alongside the cloud endpoint identity stages above. Preview the Terraform plan or Bicep what-if before deploying. For hybrid clients, route to the subnet over VPN or ExpressRoute and forward the public service suffixes to a resolver that can see the private zones.
2. **Test from a registered Windows file server.** Confirm both endpoint connections show Approved. Compare the A records for the Files hostname and the four Sync hostnames (management, syncp, syncs and monitoring) on the endpoint NIC with their assigned private IPs. Use `Test-NetConnection <host> -Port 443` for agent traffic to both services and `Test-NetConnection <account>.file.core.windows.net -Port 445` for direct SMB. From a client with share and file permissions, read a known test file from the UNC share. Write a uniquely named test file to the server endpoint and compare its SHA-256 with the copy on the share after sync.
3. **Restrict public clients.** Keep the same endpoint and zone settings and switch the restriction flag to true. File Sync accepts private endpoints only. The storage firewall denies ordinary public clients and retains the trusted Azure services exception needed by File Sync. Repeat the private read and sync checks, then verify that the same authorized SMB client cannot read the share from outside the private network. To reopen the previous client path during rollback, set the flag to false and retain both endpoints.

```hcl
private_network = {
  subnet_id              = "<endpoint subnet resource ID>"
  file_zone_id           = "<Azure Files private DNS zone resource ID>"
  sync_zone_id           = "<File Sync private DNS zone resource ID>"
  restrict_public_access = false
}
```

Domain integration, share permissions, server registration, backup and the hybrid network are supplied by the target environment. [Enterprise cloud file share architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-files-private)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageSync/storageSyncServices.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.StorageSync/storageSyncServices.
