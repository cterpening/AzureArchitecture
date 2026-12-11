# Access the private Azure file share with AD DS

This procedure connects domain-joined Windows clients directly to `share-sync`. Azure Files checks the synchronized identity's Azure role at the share, then checks its AD DS SID against the file or directory ACL. The cloud endpoint and File Sync server registration continue to serve their existing purposes. [Private AD DS architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/hybrid/azure-files-on-premises-authentication) · [Hybrid file share architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/azure-file-share)

## Prepare the private route and identities

1. Provision the base storage account and share using the starter. Use the private endpoint and firewall stages in the README, or use existing private endpoints managed by the network team. From the on-premises site, confirm a routed VPN or ExpressRoute connection, a linked `privatelink.file.core.windows.net` zone and an AD DNS conditional forwarder for `file.core.windows.net` to the Azure DNS Private Resolver inbound endpoint or DNS forwarder. Record the **file** private endpoint NIC address from Azure. Clients use `<account>.file.core.windows.net` for both DNS and Kerberos. The file server also needs the File Sync endpoints if operating a cache. [Private network preparation](README.md#private-access-for-an-enterprise-file-share) · [Azure Files DNS forwarding](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-networking-dns)
2. Confirm the Windows client can reach AD DS and its KDC, uses domain time, resolves the normal Azure Files hostname to the recorded private address and reaches TCP 445. Use three distinct AD security groups for readers, contributors and ACL administrators. Synchronize the groups and member test users to the subscription's Microsoft Entra tenant. Record each group's Entra **object ID** for role assignment and the corresponding AD **SID** for ACLs. Identify a fourth test user with no SMB role from the share or its parent scopes. Group membership may need a new Windows sign-in. [Share-level permissions](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-identity-assign-share-level-permissions)
3. Review every share on the storage account before adopting it. AD DS is an **account-wide identity source** and this mode sets the account's default share permission to `None`. Inventory existing identity settings, explicit grants and inherited/default access first. Use a dedicated account or reconcile other shares' access with their owners before changing an existing source or default. Keep any existing File Sync identity and service-to-storage grants. [Azure Files identity overview](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-active-directory-overview)

## Join or adopt the storage identity

On an authorized domain-joined management host, use the supported AzFilesHybrid module and its documented prerequisites. Supply the subscription, account, and the delegated OU where the storage identity belongs. For a new join, run the following after setting the variables to real values. The command creates the domain object, establishes the Kerberos credential and configures the account. For an existing join, start with the inspection commands and verify the SPN and domain object. Keep Kerberos and storage keys out of templates, state, transcripts and parameter files. [Join and troubleshoot AD DS authentication](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-identity-ad-ds-enable)

```powershell
Set-AzContext -SubscriptionId $subscriptionId
Join-AzStorageAccount -ResourceGroupName $resourceGroup -StorageAccountName $account `
    -SamAccountName $samName -DomainAccountType ComputerAccount `
    -OrganizationalUnitDistinguishedName $ou
```

```powershell
$storage = Get-AzStorageAccount -ResourceGroupName $resourceGroup -Name $account
$storage.AzureFilesIdentityBasedAuth | Select-Object DirectoryServiceOptions, DefaultSharePermission
$storage.AzureFilesIdentityBasedAuth.ActiveDirectoryProperties
setspn -Q "cifs/$account.file.core.windows.net"
Debug-AzStorageAccountAuth -ResourceGroupName $resourceGroup -StorageAccountName $account -Verbose
```

Verify a single SPN on the intended object, the domain and storage object SIDs, and the account's computer or service-logon identity. Maintain the AD object's password and its matching storage Kerberos key using the supported rotation procedure. [Update the AD DS storage identity password](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-identity-ad-ds-update-password)

## Apply the share grants

Set the following block in the same Terraform configuration that manages the existing account. Replace every example value with the inspected join metadata or a synchronized group's actual object ID, and retain the existing network and cloud endpoint inputs. Set `ARM_SUBSCRIPTION_ID`, keep refresh enabled, and inspect a saved plan before applying it. AzureRM owns the six directory attributes below. The domain join owns the SPN, account type, SAM name and Kerberos credential. For a change of AD identity, complete the join operation and then adopt the returned properties. Keep the AD input in future deployments of the joined account.

```hcl
ad_ds = {
  domain_name         = "corp.example.org"
  netbios_domain_name = "CORP"
  forest_name         = "example.org"
  domain_guid         = "00000000-0000-0000-0000-000000000002"
  domain_sid          = "S-1-5-21-111-222-333"
  storage_sid         = "S-1-5-21-111-222-333-1001"
  groups = {
    readers      = "00000000-0000-0000-0000-000000000010"
    contributors = "00000000-0000-0000-0000-000000000011"
    acl_admins   = "00000000-0000-0000-0000-000000000012"
  }
}
```

For Bicep, supply the same joined properties in the deployment parameters. Preserve `samAccountName` without a trailing dollar sign and the `accountType` reported by Azure. Preview the deployment with `az deployment group what-if`.

```bicep
param adDs = {
  domainName: 'corp.example.org'
  netBiosDomainName: 'CORP'
  forestName: 'example.org'
  domainGuid: '00000000-0000-0000-0000-000000000002'
  domainSid: 'S-1-5-21-111-222-333'
  azureStorageSid: 'S-1-5-21-111-222-333-1001'
  samAccountName: 'stfilesyncprod'
  accountType: 'Computer'
  groups: {
    readers: '00000000-0000-0000-0000-000000000010'
    contributors: '00000000-0000-0000-0000-000000000011'
    aclAdmins: '00000000-0000-0000-0000-000000000012'
  }
}
```

Both configurations assign **Storage File Data SMB Share Reader**, **Storage File Data SMB Share Contributor** and **Storage File Data SMB Admin** only on `fileServices/default/shares/share-sync`. Allow time for role propagation. If an equivalent assignment already exists, adopt it into Terraform or reconcile its existing assignment ID before deploying Bicep so that deployment does not attempt to create a duplicate. For Terraform, the address is `azurerm_role_assignment.smb_group["readers"]`, `["contributors"]` or `["acl_admins"]`. Take a state backup before importing. Bicep derives the assignment name from the share ID, group ID and built-in role ID. [Azure storage roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/storage) · [Configure directory and file ACLs](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-identity-configure-file-level-permissions)

## Mount and prove the effective permissions

Use four fresh Windows sign-ins or isolated domain-joined clients, with distinct nonoverlapping test identities. Use their normal Windows domain credentials and remove stored credentials for this host from the dedicated test clients. Resolve the hostname and check the private IP, SMB port and CIFS ticket under each identity. If a drive letter is needed for Explorer, use an unused letter in that user's session and remove only that mapping when finished. The acceptance script uses the same UNC without a drive letter.

```powershell
Resolve-DnsName "$account.file.core.windows.net" -Type A
Test-NetConnection "$account.file.core.windows.net" -Port 445
klist get "cifs/$account.file.core.windows.net"
net use Z: "\\$account.file.core.windows.net\share-sync" /persistent:no
# After using the test mapping
net use Z: /delete
```

Choose one new run GUID and use it for every step. The admin needs permission to create a directory in the share root. Use the `client/Test-HybridShare.ps1` script under each identity with the actual endpoint IP and expected signed-in user SID. It works in a dedicated `access-check-<GUID>` folder. It grants inheritable FullControl to ACL administrators, Modify to contributors and ReadAndExecute to readers, so incoming broad ACLs from the share root do not grant access to the probe. It creates one proof file, never changes the root ACL, and refuses to change existing folders with differing ACLs.

```powershell
# Use identical values in all four sign-ins.
$common = @{ StorageAccount = $account; PrivateEndpointIp = $fileEndpointIp; RunId = $runGuid }
# Admin session. Group SIDs come from AD DS. Test user SIDs come from the directory or whoami /user.
./client/Test-HybridShare.ps1 @common -Mode Initialize -ExpectedUserSid $adminUserSid `
    -AdminGroupSid $adminGroupSid -ContributorGroupSid $contributorGroupSid -ReaderGroupSid $readerGroupSid
# Contributor session. Appends and reads back a marker on the same file.
./client/Test-HybridShare.ps1 @common -Mode Contributor -ExpectedUserSid $writerUserSid
# Reader session. Reads that file and requires a write-open to be denied.
./client/Test-HybridShare.ps1 @common -Mode Reader -ExpectedUserSid $readerUserSid
# Unassigned session. Reading that exact file must return access denied.
./client/Test-HybridShare.ps1 @common -Mode Denied -ExpectedUserSid $deniedUserSid
```

Repeat the allowed and denied cases after restricting public access. The denied run requires a valid domain ticket and a reachable private SMB endpoint. A missing probe, network error or failed Kerberos check is a test failure. Record the account, share, group and user IDs, private address, role scope, and outcome per identity. If a synced Windows server is in the deployment, repeat the existing File Sync replication check with a dedicated test file. Validate key rotation and client access in the target environment. To retire the probe, its owner can remove the single run folder after recording the results.

The local Terraform plans and Bicep snapshots exercise the directory metadata and the share grants. Run `pwsh -File client/tests/Test-ShareAccess.ps1` on Windows to test the ACL and read/write/deny logic against a disposable NTFS folder. The target environment supplies the domain and storage join, DNS and routes, Kerberos tickets, synchronization and real SMB authorization.
