# Teamcenter Windows FSC storage on Azure NetApp Files

This profile places a private SMB file volume beside the active Windows Teamcenter File Management System (FMS) volume server and an asynchronous recovery volume beside the standby server in another availability zone of the same region. Both volumes use NTFS permissions, SMB 3 encryption and Standard network features. The primary holds the authoritative named-reference files. Teamcenter keeps item, revision and dataset relationships in its database. Keep the FSC/FCC caches and the database’s data and logs separate from this file volume. [Microsoft Teamcenter storage architecture](https://learn.microsoft.com/azure/architecture/example-scenario/manufacturing/teamcenter-plm-netapp-files) · [Siemens Teamcenter baseline on Azure](https://learn.microsoft.com/azure/architecture/example-scenario/manufacturing/teamcenter-baseline)

## Provision the two file volumes

Supply an existing AD-connected NetApp account with two adequately sized Premium automatic-QoS pools, or use the same pool if it supports both placements and has room for both quotas. Supply a delegated ANF subnet, two supported zones, working AD DS/DNS and private TCP 445 connectivity from both volume servers. Confirm zonal capacity and cross-zone replication support first. Use unique creation tokens in the account. Place the active FSC and primary volume in the first zone, and the recovery FSC and replica in the second. The profile preserves the original starter when the option is omitted. [Cross-zone requirements](https://learn.microsoft.com/azure/azure-netapp-files/replication-requirements) · [Create a cross-zone relationship](https://learn.microsoft.com/azure/azure-netapp-files/create-cross-zone-replication)

For either Terraform variant, retain the starter’s normal inputs and add this object to the deployment’s variables. Use the actual values for the account, pools and network.

```hcl
teamcenter_fsc = {
  resource_group = "rg-teamcenter"
  account        = "anf-fsc"
  location       = "eastus2"
  subnet_id      = "/subscriptions/<subscription>/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/plm/subnets/netapp"
  prefix         = "cad"
  primary_zone   = "1"
  replica_zone   = "2"
  primary_pool   = "fsc"
  replica_pool   = "drpool"
  quota_gib      = 1024
}
```

For Bicep, start with [the example parameters](../bicep/teamcenter-example.bicepparam). To use the AVM Bicep variant, place a copy next to its `main.bicep`. Review both volume IDs, quotas, zones, CIFS/NTFS settings, subnet, source linkage and the 10-minute replication schedule in the plan or what-if. Both formats deploy into the specified storage resource group. Check existing bindings before adopting existing volumes. Changes to paths, encryption or replication can require replacement.

Retrieve `teamcenter_fsc_volume_ids` or `teamcenterFscVolumeIds`. Native Terraform’s pinned AzureRM provider authorizes the new replication relationship during destination creation. For Bicep and AVM Terraform, use `az netappfiles volume replication approve --ids $primaryId --remote-volume-resource-id $replicaId` for a newly unapproved pair after checking both IDs. Inspect `az netappfiles volume replication status --ids $replicaId` for initialization, the last successful transfer and lag. An interval of 10 minutes does not guarantee a particular recovery point. [Replication status](https://learn.microsoft.com/azure/azure-netapp-files/cross-region-replication-display-health-status)

## Register the volume with FMS

1. Obtain the private UNC for each volume using Azure’s mount instructions or `az netappfiles volume show --ids $primaryId --query '{share:creationToken,hosts:mountTargets[].smbServerFqdn}'`. Use the FQDN for Kerberos. On the appropriate Windows volume server, check name resolution and `Test-NetConnection $smbFqdn -Port 445`. After a connection is opened, inspect `Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,Encrypted,UserName` in the service’s logon context.
2. Identify the actual dedicated FMS/FSC domain service account or gMSA and its recovery equivalent. On the dedicated share, grant the service identities the share and NTFS rights that the supported FMS release requires to create, modify, read, rename and delete files in its volume directory. Use the storage administrator and narrowly scoped groups. Retain administrative recovery access and verify an ordinary Teamcenter user cannot browse the ANF file volume directly. Teamcenter authorizes application users through its own access rules. [ANF share and NTFS permissions](https://learn.microsoft.com/azure/azure-netapp-files/azure-netapp-files-create-volumes-smb#modify-smb-share-permissions)
3. In the licensed Teamcenter administration tools, register or select a dedicated test FMS volume for the primary UNC, assign its FSC and test group, and activate it using the procedure for the deployed release. Use a test account with dataset write permission. Keep the standby mapping inactive. Record the logical volume ID and both physical paths. Store only files written through Teamcenter in that managed volume.

## Check in and retrieve a CAD named reference

Use two separate Teamcenter client hosts with independent client caches. On client A, run the following in a new local staging directory.

```powershell
python ./named_reference.py fixture .\trial.stl
```

Create a disposable item/revision and a binary dataset type that your site configures for STL. Attach it to the revision. Import the fixture as its named reference through Teamcenter and complete check-in. In the client properties or approved SOA inspection tools, collect the revision UID, dataset UID, ImanFile UID, and exact named-reference name. Confirm the expected logical volume and the FSC that handled the operation in the FMS logs. Record these from the application rather than deriving them from a local path.

```powershell
python ./named_reference.py record .\trial.stl --receipt .\checkin.json --revision-uid $revisionUid `
  --dataset-uid $datasetUid --file-uid $fileUid --named-reference $referenceName --client $clientA --fsc $observedFsc
```

Transfer only the receipt and the verifier to client B. From a fresh client cache, sign in as an authorized read-only user, open the same revision and export the original named reference through Teamcenter to a new local staging path. Get the IDs and FSC again from that retrieval. Use the exported CAD file and observed values:

```powershell
python ./named_reference.py verify .\downloaded.stl --receipt .\checkin.json --verification .\retrieval.json `
  --revision-uid $revisionUid --dataset-uid $datasetUid --file-uid $fileUid `
  --named-reference $referenceName --client $clientB --fsc $observedFsc
```

The verifier requires different client and recording hosts. It checks the bytes, SHA-256, revision, dataset, ImanFile UID and named-reference name. Keep both receipts, release information and FMS logs. Verify an unauthorized application user cannot retrieve the dataset. The file utility operates only on the local original or exported copy; the check-in and retrieval use the licensed product.

## Rehearse zone recovery

Coordinate database and file-volume recovery. Teamcenter metadata can commit before its referenced file reaches the asynchronous replica. For a rehearsal, quiesce authorized test changes, keep the old writer offline, retain a known database recovery point and verify ANF transfer completion for the corresponding checked-in CAD file. Coordinate promotion, storage/NTFS checks, database recovery and FMS remapping with the product and storage owners. Confirm only the recovery location accepts writes. Run the same independent export with `--after-failover` and the FSC observed in the recovery zone. The verifier then requires a different FSC as well. Record observed RPO/RTO and authorize any later reverse resynchronization against the verified data owner. [ANF disaster recovery operations](https://learn.microsoft.com/azure/azure-netapp-files/cross-region-replication-manage-disaster-recovery)

Run `python -m unittest discover -s teamcenter` from the starter root for local fixture and receipt checks. The fixture is a unique, watertight binary STL tetrahedron. The local tests exercise valid transfers and rejected data, identifiers and hosts. Azure SMB authentication, replication, a licensed Teamcenter check-in, cross-node cold-cache retrieval and coordinated recovery require an authorized environment.

## Active Workspace and product revisions

The [baseline spoke and revision workflow](baseline/README.md) covers client sign-in, web-to-enterprise-to-SQL listener access and an independently reopened product revision.
