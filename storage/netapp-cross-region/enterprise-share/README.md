# Regional SMB recovery with Azure NetApp Files and DFS Namespaces

This companion creates a primary SMB volume and a cross-region data protection volume in existing AD-connected Azure NetApp Files accounts. Clients use one Windows DFS Namespace path. After the storage operator promotes the destination, the referral script checks the actual volume and the recovery file before switching the DFS folder targets. Promotion and reverse resynchronization are operator-triggered. [Enterprise file share architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/enterprise-file-shares-disaster-recovery) · [Azure NetApp Files disaster recovery](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-manage-disaster-recovery)

## Deploy the volume pair

Set the `tags` input in either language to supply your environment, workload, owner, cost center and data classification. Both regional volumes receive the merged tags. To export each volume's metrics, supply an existing Log Analytics workspace ARM ID in `log_analytics_workspace_id` (Terraform) or `logAnalyticsWorkspaceId` (Bicep). This creates one `AllMetrics` diagnostic setting on each volume. Without a workspace ID, existing monitoring remains under its current owner. The ANF account owner manages its identity and AD connection. The CIFS volume resource has no managed identity property. [Supported volume metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-netapp-netappaccounts-capacitypools-volumes-metrics) · [Volume properties](https://learn.microsoft.com/azure/templates/microsoft.netapp/2025-01-01/netappaccounts/capacitypools/volumes) · [NetApp account identity](https://learn.microsoft.com/azure/templates/microsoft.netapp/2025-01-01/netappaccounts)

Use two existing Premium pools with sufficient capacity in a supported region pair, separate delegated ANF subnets, and working AD DS, DNS and SMB connectivity in each region. Connect both NetApp accounts to the AD domain before creating CIFS volumes. Configure domain-integrated DFS Namespace servers reachable during a regional outage. Use unique creation tokens in each SMB namespace. Confirm the two pool service levels, available quota and the cross-region replication schedule with the storage owner. [Replication prerequisites](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-requirements-considerations) · [Create SMB volumes](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-create-volumes-smb)

Choose one native entry point. Use separate state or deployment ownership from the pool starter. For existing volumes, inspect their ARM IDs and replication direction and import/adopt them before planning. Compare both volumes, delegated subnets, CIFS protocol, quota, and source ID. A replica relationship or path change can replace the volume. Review the parent starter's two resource group definitions before using it to create pools: both Terraform group blocks currently use the same name, although each region specifies a different group location. The companion accepts distinct group names or a common existing group and never creates resource groups or pools.

- **Terraform.** Use Terraform 1.11 or later and set `ARM_SUBSCRIPTION_ID`. Copy `terraform/terraform.tfvars.example` to `terraform/terraform.tfvars` and set actual site values. Run `terraform -chdir=terraform init` and `terraform -chdir=terraform plan -out=share.tfplan`, review the result, then apply the saved plan. Retrieve the resource IDs with `terraform -chdir=terraform output -json volume_ids`. AzureRM 5.16.0 authorizes the relationship at the source as part of destination creation. [Provider implementation](https://github.com/hashicorp/terraform-provider-azurerm/blob/v5.16.0/internal/services/netapp/resources/netapp_volume/r_create.go)
- **Bicep.** Copy `bicep/example.bicepparam` to `bicep/site.bicepparam` and set the two site objects. Run `az deployment sub what-if --location <deployment-region> --parameters bicep/site.bicepparam` and review before creating the deployment. Read the `volumeIds` output. For a newly created, unapproved pair, authorize the destination at the source with `az netappfiles volume replication approve --ids $primaryId --remote-volume-resource-id $secondaryId`. Check the IDs before approval. [Replication setup](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-create-peering)

Wait for initialization to complete and record the destination's `mirrorState`, `relationshipStatus`, latest completed transfer and lag. A 10-minute schedule is an interval, not a guaranteed recovery point. Obtain the client UNC for each region from the actual volume's SMB server FQDN and creation token, for example `\\server.example.org\enterprise-primary`. Use the DNS hostnames returned by Azure. [Replication status fields](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-display-health-status)

```powershell
az netappfiles volume show --ids $primaryId --query '{share:creationToken,hosts:mountTargets[].smbServerFqdn}'
az netappfiles volume show --ids $secondaryId --query '{share:creationToken,hosts:mountTargets[].smbServerFqdn}'
az netappfiles volume replication status --ids $secondaryId
```

## Prepare the namespace and recovery point

From a domain management host with DFSN tools, create a **new test DFS folder** beneath an existing domain-based namespace. Use an available folder path, the actual region-specific UNCs and a client with SMB access to both regions. For an existing test folder, inspect its targets instead of creating it again. Initially only the primary target should be online.

```powershell
New-DfsnFolder -Path $dfsFolder -TargetPath $primaryUnc -State Online
New-DfsnFolderTarget -Path $dfsFolder -TargetPath $secondaryUnc -State Offline
Get-DfsnFolderTarget -Path $dfsFolder
```

Choose a unique marker filename in the share root, write a distinguishable payload to it through the test namespace, and set representative file ACLs. From the management host, store the reference outside the replicated volumes. Freeze further marker edits and wait for replication to finish. Record the primary writer's last application checkpoint as well. The single file is an acceptance sample for content and permissions. [DFS folder targets](https://learn.microsoft.com/en-us/powershell/module/dfsn/new-dfsnfoldertarget)

```powershell
Import-Module ./DfsCutover.psm1
$marker = 'dr-' + [guid]::NewGuid().ToString() + '.txt'
$stream = [IO.File]::Open((Join-Path $dfsFolder $marker), 'CreateNew', 'Write', 'None')
try {
    $bytes = [Text.Encoding]::UTF8.GetBytes("Primary checkpoint $([DateTimeOffset]::UtcNow)")
    $stream.Write($bytes, 0, $bytes.Length)
} finally { $stream.Dispose() }
Get-ShareProof (Join-Path $dfsFolder $marker) | ConvertTo-Json | Set-Content $proofFile
```

## Fail over and verify client access

1. Quiesce the application and fence writes to the old target, including direct UNC users, open files and cached DFS referrals. Offline DFS referrals alone cannot fence an existing SMB session. Compare the last completed transfer with the accepted recovery point. Determine which site is authoritative before promoting the replica.
2. On the destination, verify `Mirrored` and `Idle`. Follow the service's Break Peering operation and wait for `Broken` and `Idle`. The destination becomes writable. Observe the returned SMB mount instructions and check the marker directly on the destination. [Break peering](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-manage-disaster-recovery#fail-over-to-destination-volume)
3. Run the referral preview below, inspect it, then repeat without `-WhatIf`. The command reads current replication state from Azure, matches the requested target against the actual Azure volume, and compares file hash, length, owner, group and DACL. It offlines the old target before it onlines the new target. If interrupted between the two changes, diagnose the problem and rerun with the same inputs.
4. From a fresh domain-joined client session, use the **same DFS path**. Check the active referral with `dfsutil /pktinfo` and inspect or wait out the client referral cache. Verify the checkpoint, owner and ACL. Use representative identities to prove permitted writes and denied writes. Record a fresh recovery marker and proof for failback. Record actual RPO from the last confirmed application checkpoint and RTO from client recovery. Existing handles can need a reconnect.

```powershell
$cutover = @{
    NamespaceFolder = $dfsFolder; OldTarget = $primaryUnc; DesiredTarget = $secondaryUnc
    DesiredVolumeId = $secondaryId; MarkerFile = $marker; ProofFile = $proofFile
    OldWritersFenced = $true
}
./Switch-DfsShare.ps1 @cutover -WhatIf
./Switch-DfsShare.ps1 @cutover
Assert-ShareProof (Get-Content $proofFile -Raw | ConvertFrom-Json) (Get-ShareProof (Join-Path $dfsFolder $marker))
```

## Fail back

Keep the original primary fenced while the secondary is authoritative. Retain both sites' recovery evidence and reconcile any divergent writes before approving reverse resync. Reverse resync can overwrite newer source data after the common snapshot. Follow the Azure procedure on the original source, monitor reverse replication, quiesce writers on the secondary and verify the latest checkpoint has reached the original primary. Break the reverse peering on that volume when `Mirrored` and `Idle` and wait for `Broken` and `Idle`. Recheck its marker and ACL directly.

Run the same DFS script with `OldTarget=$secondaryUnc`, `DesiredTarget=$primaryUnc`, `DesiredVolumeId=$primaryId` and the **new** proof captured on the secondary. Verify the same client path, ACLs and reopened files. Reestablish the original primary-to-secondary replication, confirm the destination is protected again, and retain timestamps and recovery points for both legs. Apply Terraform or Bicep changes to the volumes only after reconciling the restored protection direction. [Reverse resync and reestablish replication](https://learn.microsoft.com/en-us/azure/azure-netapp-files/cross-region-replication-manage-disaster-recovery#resync-volumes-after-disaster-recovery)

## Local checks

```powershell
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python tests/verify_bicep.py
pwsh -File tests/Test-Cutover.ps1
```

The local checks evaluate both volume configurations, referral ordering and retries, and Windows file content and ACL comparison. A target environment is required to verify actual AD joins, initial synchronization, RPO, client referrals during a regional failure, fencing, reverse synchronization, and the recovered application's read/write behavior.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · eastus, westus2**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
