# Regional recovery for Azure Virtual Desktop

This active-passive pilot uses two pooled host pools, two desktop application groups, two workspaces and two private premium Azure Files shares. FSLogix Cloud Cache on each warm session host writes the user's profile to both regions and reads the local provider first. A controlled switch drains the source, checks for signed-out sessions and moves the pilot group's desktop entitlement. [Architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/azure-virtual-desktop/azure-virtual-desktop-multi-region-bcdr)

## Deploy the two sites

Use two dedicated resource groups and warm Windows Enterprise multi-session VMs in distinct supported AVD regions. Each VM needs its own machine identity, sufficient premium local cache space for its concurrent profiles, the same versioned application image, the FSLogix Apps service and reachability to both shares over TCP 445. The scenario uses hybrid user identities, Entra Kerberos and one synchronized pilot security group. Configure the domain and device prerequisites, obtain tenant admin consent for both Azure Files storage accounts, and apply the FSLogix directory/file ACLs on each share. Share-level RBAC alone does not supply per-user NTFS isolation. [Azure Files and Entra Kerberos](https://learn.microsoft.com/en-us/azure/storage/files/storage-files-identity-auth-hybrid-identities-enable) · [FSLogix storage permissions](https://learn.microsoft.com/en-us/fslogix/how-to-configure-storage-permissions)

Supply an existing endpoint subnet in each region and a private DNS zone for `privatelink.file.core.windows.net` already linked to both session-host networks. Set up routing or peering between the networks, DNS from both hosts, and outbound access to the AVD agent endpoints. The templates create a file private endpoint and zone group in each region and disable public network access on both storage accounts. Keep capacity allocated in the standby pool for a controlled recovery test. [Network endpoints](https://learn.microsoft.com/en-us/azure/virtual-desktop/required-fqdn-endpoint)

Use the following JSON as `regions.json`. Replace all placeholders. Storage account names must be globally unique.

```json
{
  "primary": {"resourceGroup":"rg-avd-east","location":"eastus2","storageAccount":"<primaryaccount>","subnetId":"/subscriptions/<sub>/resourceGroups/rg-avd-east/providers/Microsoft.Network/virtualNetworks/<east-vnet>/subnets/<endpoint-subnet>"},
  "secondary": {"resourceGroup":"rg-avd-central","location":"centralus","storageAccount":"<secondaryaccount>","subnetId":"/subscriptions/<sub>/resourceGroups/rg-avd-central/providers/Microsoft.Network/virtualNetworks/<central-vnet>/subnets/<endpoint-subnet>"}
}
```

From this directory, deploy one format. Set the PowerShell variables to the pilot user **group object ID**, private zone ARM ID, AD DNS domain and AD domain GUID. The deployment identity needs resource and share role-assignment permissions in both resource groups and permission to connect the private DNS zone.

```powershell
az deployment sub create -l eastus2 -f main.bicep -p 'regions=@regions.json' desktopGroupId=$group privateFileZoneId=$zone domainName=$domain domainGuid=$domainGuid logAnalyticsWorkspaceId=$logs --query properties.outputs.drill.value -o json | Set-Content drill.json
```

```powershell
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$env:TF_VAR_regions = Get-Content regions.json -Raw
$env:TF_VAR_desktop_group_id = $group
$env:TF_VAR_private_file_zone_id = $zone
$env:TF_VAR_domain_name = $domain
$env:TF_VAR_domain_guid = $domainGuid
$env:TF_VAR_log_analytics_workspace_id = $logs
terraform init
terraform apply
terraform output -json drill | Set-Content drill.json
```

Supply the existing central Log Analytics workspace resource ID as `$logs`. Both pools send broker connection, checkpoint, management and error events there. Each region creates an observer managed identity with Reader scoped to its own host pool. Attach the regional identity to your monitoring runner to query session-host and user-session health without granting it cutover permissions. Override the default CAF labels with `tags`.

## Register and configure both pools

1. Use an authorized operator to issue a short-lived registration token for each named host pool with `New-AzWvdRegistrationInfo`. Use a supported, domain-joined or hybrid-joined warm Windows VM for each pool, with unique computer names. Use Microsoft's current production AVD Agent and Agent Boot Loader MSI downloads on each host. [Registration instructions and signed downloads](https://learn.microsoft.com/en-us/azure/virtual-desktop/add-session-hosts-host-pool)
2. In an elevated PowerShell session on the correct Windows VM, run the commands below. Supply the pool-specific token using the secure prompt. The script validates both Microsoft signatures before executing the corresponding installer. Confirm the expected host appears as **Available** in the correct pool. Existing registered machines keep their current registration. A host registered to another pool needs a deliberate migration.
3. Run the Cloud Cache configuration on each session host with its own region first. Confirm the private name resolution of both storage accounts and the pilot user's effective SMB rights. On a signed-in pilot session, inspect the FSLogix CloudCache/Operational log and `Get-CloudCacheProvider` for both providers. Verify there is enough room for cache flushes. A share outage can permit sign-out against the remaining provider, so verify both provider copies before beginning a planned drill. [Cloud Cache tutorial](https://learn.microsoft.com/en-us/fslogix/tutorial-cloud-cache-containers) · [Cloud Cache provider status](https://learn.microsoft.com/en-us/fslogix/utilities/powershell/get-cloudcacheprovider)

```powershell
$token = Read-Host 'Short-lived registration token for this pool' -AsSecureString
../session-hosts/Register-SessionHost.ps1 -AgentMsi ./agent.msi -BootloaderMsi ./bootloader.msi -RegistrationToken $token
./Set-CloudCache.ps1 -DrillJson ./drill.json -Site primary
```

Use `-Site secondary` on the recovery host. File storage, private networking and idle warm capacity incur Azure charges.

## Rehearse failover and failback

Keep the pilot group's desktop entitlement under a single recovery job. Independent direct or inherited desktop assignments can grant access outside this pilot. Give the recovery identity session-host read/update, user-session read and Desktop Virtualization User assignment management at the two application groups. Use one serialized pipeline or recovery workstation. The client also locks concurrent invocations on a single machine. If an operation is interrupted, repeat the same target to reconcile the managed assignment. Initial activation, failover and failback use the same client.

```powershell
python -m pip install requests
$env:ARM_ACCESS_TOKEN = az account get-access-token --resource https://management.azure.com/ --query accessToken -o tsv
python cutover.py drill.json primary
```

1. Refresh the pilot user's Windows App feed and open the primary desktop. In that user session, run `./Profile-Canary.ps1 -Mode Write -RunId <new-guid> -RequireFsLogix`. Record the host, run ID, digest and UTC time outside the profile. Confirm both Cloud Cache providers are healthy and current. Sign out fully to flush the profile.
2. Run `python cutover.py drill.json secondary`. An unavailable destination leaves the original pool accepting users. A source pool with live or disconnected sessions stays drained and retains its entitlement until the users sign out. The client reads back source drain, removes only its deterministic role assignment, verifies removal, enables available recovery hosts and grants the pilot group the recovery desktop. It never forcibly signs users out. Allow for ARM role propagation and Windows App feed refresh.
3. Sign in on the standby desktop as the same user. Record the new host and run `./Profile-Canary.ps1 -Mode Read -RunId <same-guid> -ExpectedDigest <recorded-sha256> -RequireFsLogix`. Verify the requested application launches, the digest matches and the temporary-profile guard did not trigger. Create a second marker before signing out. Record observed reconnection time and any unreplicated changes.
4. Bring the primary hosts and profile provider back to health. Check that profiles have flushed to both providers. Run `python cutover.py drill.json primary`, sign in and verify both markers. A total loss of the source management plane requires separate operator fencing of the original desktop and protection against simultaneous profile use. This client performs the controlled drill with source state visible. Measured production RPO and RTO depend on tenant conditions.

## Local checks

```shell
terraform init
terraform test
python tests/test_infra.py --bicep bicep
docker build -t avd-smb-drill:local -f tests/Dockerfile.smb tests
python tests/drill.py --image avd-smb-drill:local
```

The drill uses PowerShell 7, Python with requests and Docker. Two isolated Samba servers store real, distinct copies of the profile markers. The test copies them over SMB to simulate a completed FSLogix flush, stops the primary server, exercises the cutover client against an ARM fixture, and checks both digests on failback. The fixture verifies single-region feed entitlement, blocked cutover with unavailable hosts or live sessions, and replay. Windows App, broker registration, FSLogix VHDX replication, tenant authorization and a real user session need licensed Windows hosts in Azure.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · centralus, eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.60 | $48.70 | $584.40 |
| Including example usage | $1.60 | $48.74 | $584.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
