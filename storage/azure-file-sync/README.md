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

Before opting in on an existing deployment, save the storage account's public-network setting, complete firewall policy and the Storage Sync Service's incoming traffic policy. These read-only commands return the values to map to `baseline`.

```sh
az storage account show --ids "$STORAGE_ACCOUNT_ID" --query '{publicNetworkAccess:publicNetworkAccess,networkRuleSet:networkRuleSet}' --output json
az resource show --ids "$STORAGE_SYNC_ID" --api-version 2025-12-01 --query properties.incomingTrafficPolicy --output tsv
```

Supply every IP rule, allowed subnet, trusted-service bypass and resource-instance rule, including its tenant ID. Use an empty bypass list for `None`. Keep this baseline for subsequent deployments. Both templates manage the complete firewall policy, including incremental Bicep deployments. For a perimeter-managed account or rules outside this input, such as IPv6 ranges, extend the template to represent the existing policy before adoption. If a separate firewall resource already manages the rules, reconcile ownership before using this option. [Storage network security](https://learn.microsoft.com/en-us/azure/storage/common/storage-network-security)

1. **Prepare the routes.** Supply the endpoint IDs and baseline with the restriction flag set to false. The templates apply the declared baseline while creating both endpoints. Review the Terraform plan or Bicep what-if against the saved settings. For hybrid clients, route to the subnet over VPN or ExpressRoute and forward the public service suffixes to a resolver that can see the private zones.
2. **Test from a registered Windows file server.** Confirm both endpoint connections show Approved. Compare the A records for the Files hostname and the four Sync hostnames (management, syncp, syncs and monitoring) on the endpoint NIC with their assigned private IPs. Use `Test-NetConnection <host> -Port 443` for agent traffic to both services and `Test-NetConnection <account>.file.core.windows.net -Port 445` for direct SMB. From a client with share and file permissions, read a known test file from the UNC share. Write a uniquely named test file to the server endpoint and compare its SHA-256 with the copy on the share after sync.
3. **Restrict public clients.** Set the restriction flag to true with the same baseline. The storage firewall changes to `Deny`, removes IP and subnet exceptions and retains the declared trusted-service and resource-instance exceptions. The storage public endpoint retains its original enabled or disabled setting. File Sync accepts private endpoints only. Verify that your access exceptions permit service-to-storage sync before cutover. Repeat the private read and sync checks and verify that the same authorized SMB client cannot read from outside the private network. To roll back, set the flag to false with the same baseline and endpoint IDs.

This Terraform example shows an account with a deny-by-default firewall and one allowed IP. Replace the sample with the actual policy. Bicep uses the same structure with camel-case names, for example `privateNetwork`, `baseline.publicNetworkAccess`, `baseline.resourceAccessRules` and `baseline.incomingTrafficPolicy`.

```hcl
private_network = {
  subnet_id              = "<endpoint subnet resource ID>"
  file_zone_id           = "<Azure Files private DNS zone resource ID>"
  sync_zone_id           = "<File Sync private DNS zone resource ID>"
  restrict_public_access = false
  baseline = {
    public_network_access   = "Enabled"
    default_action          = "Deny"
    bypass                  = ["AzureServices"]
    ip_rules                = ["203.0.113.10"]
    subnet_ids              = []
    resource_access_rules   = [] # Each entry has resource_id and tenant_id.
    incoming_traffic_policy = "AllowVirtualNetworksOnly"
  }
}
```

For domain-joined clients, both native templates can adopt the joined AD DS storage identity and assign reader, contributor and ACL administrator groups on this share. The client workflow checks the private route and proves read, write and denied access on the same file. The target environment supplies the domain join, server registration, hybrid network and backup. [Hybrid AD DS setup and SMB acceptance](HYBRID_ACCESS.md) · [Enterprise cloud file share architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-files-private)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageSync/storageSyncServices.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.StorageSync/storageSyncServices.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.64 | $19.42 | $232.98 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
