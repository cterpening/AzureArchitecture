# SQL Server on Windows VMs with Azure NetApp Files

The optional native Terraform and Bicep configurations create distinct **continuously available ANF SMB volumes** for SQL Server user database data and transaction logs. Both use NTFS security and the specified availability zone. SQL Server connects with its Windows service identity over UNC paths. The storage example accepts an existing AD-connected NetApp account and Premium pool. The starter continues to manage its original, separate NFS workload. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/file-storage/sql-server-azure-netapp-files) · [SMB continuous availability for SQL Server](https://learn.microsoft.com/en-us/azure/azure-netapp-files/enable-continuous-availability-existing-smb)

## Provision and map the shares

1. Supply a supported Windows SQL Server VM, an existing Premium ANF pool with automatic QoS, its AD-connected account, a delegated ANF subnet in the same region, and a supported zone. The example places the data and log volumes in the SQL VM's zone. Confirm routing, domain and DNS connectivity, SMB port 445, subscription quota and the account's SQL Server continuous-availability prerequisites. Size each volume for measured capacity, throughput and latency. This layout provisions user database storage. A failover cluster or availability group needs its own compute, quorum, listeners and recovery design.
2. In native Terraform, copy [sql-server.tfvars.example](../terraform/sql-server.tfvars.example), set the actual pool and network values, and run `terraform plan -var-file=<file>` in `terraform/` with the intended backend and `ARM_SUBSCRIPTION_ID`. The `sql_server_volumes` output identifies the shares and mount-target hostnames. For Bicep, copy [sql-server-example.bicepparam](../bicep/sql-server-example.bicepparam), retain existing starter inputs, and run `az deployment group what-if --resource-group <starter-group> --parameters <file>`. The deployment identity needs rights in the supplied ANF resource group. Bicep returns `sqlServerVolumeIds`. Review the two IDs, distinct creation tokens, pool, network, zone, quotas and continuous availability before applying a deployment. When adopting, compare Azure volume IDs to existing Terraform bindings or Bicep ownership. Changing a path or continuity option can replace a deployed Terraform volume.
3. From the Windows SQL VM, use the real NetApp mount instructions and DNS names for both shares. Obtain the server FQDN with `az netappfiles volume show --ids <volume-id> --query 'mountTargets[].smbServerFqdn'`. Example paths are `\\sqlanf.corp.example\ledger-data\dbfiles` and `\\sqlanf.corp.example\ledger-log\dbfiles`. Check the service ticket for `cifs/<server-fqdn>` and TCP 445. After opening the actual shares, run `Get-SmbConnection | Select-Object ServerName,ShareName,Dialect,ContinuouslyAvailable` in an elevated session on the SQL host, and verify active data and log connections report continuous availability. [NetApp SMB volumes](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-create-volumes-smb)

## Give the SQL identities access

Identify the Database Engine and SQL Server Agent service identities with SQL Server Configuration Manager, and confirm the AD identities as seen by the SMB server. A domain service account or gMSA uses its own domain identity. For a local system service connecting to a remote share, use the domain computer account. Include the authorized setup/DBA group. Review the actual identities on all participating Windows hosts. [Microsoft SQL Server SMB permissions](https://learn.microsoft.com/en-us/sql/database-engine/install-windows/install-sql-server-with-smb-fileshare-as-a-storage-option)

Use the ANF SMB administrator to set **share permissions and NTFS permissions** for those principals on each dedicated share and database directory. Use the Windows Shared Folders MMC connected to the actual NetApp SMB server for the share ACL, then create the database directory on the share as an authorized administrator. Grant Full Control to the Engine, Agent and the authorized setup/DBA group and restrict other access to the organization's policy. Use the same process on an independent backup share for authorized backup and restore identities. Retain required recovery and administrator access. Existing folders and ACLs require the storage owner's review before changes.

For new, empty data and log directories, this example grants explicit inheritable rights. Use real AD SIDs so names and trailing gMSA dollar signs cannot be misinterpreted. Inspect `icacls` and the share permissions afterwards, including inherited or explicit grants and denies. Disconnect existing non-service test sessions before verifying SQL Server's own connection. [Manage ANF SMB share permissions](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-create-volumes-smb#modify-smb-share-permissions)

```powershell
foreach ($path in @($dataDirectory, $logDirectory)) {
    $rights = @($engineSid, $agentSid, $dbaSid) | Sort-Object -Unique |
        ForEach-Object { "*${_}:(OI)(CI)F" }
    & icacls.exe $path /grant:r $rights
    if ($LASTEXITCODE) { throw "Could not assign the reviewed SQL principals on $path" }
    # For a new dedicated directory only, remove inherited ACEs after the explicit DBA grant.
    & icacls.exe $path /inheritance:r
    if ($LASTEXITCODE) { throw "Could not finish the new directory's ACL on $path" }
    & icacls.exe $path
}
```

## Prove database creation, backup and restore

Use a permitted **nonproduction** SQL Server instance. Prepare its data and log directories on the two ANF volumes and a separate backup UNC in an independently protected location. The Windows identity running sqlcmd needs permission to create test databases and run backup, restore and consistency checks. SQL Server's service identity performs file access on each UNC.

```powershell
python ./sql-server/build_restore_rehearsal.py --data $dataDirectory --log $logDirectory `
    --backup $independentBackupDirectory --output .\anf-restore.sql
# Inspect the unique names and all file paths before connecting.
sqlcmd -S $testInstance -d master -E -b -x -i .\anf-restore.sql
```

The script creates a uniquely named test database on the selected data/log volumes, writes a known marker, and takes a copy-only backup with checksums. It verifies the backup, restores it as a second database with separate files, checks the restored marker and physical file paths, and runs `DBCC CHECKDB`. Retain the printed IDs, file paths, SQL Server messages, timestamps and SMB connection evidence. Check the Agent's effective access under its configured identity if jobs will perform file operations. Verify an unrelated user cannot write the dedicated paths. The two databases and backup remain for inspection; have the test owner remove those specific artifacts after acceptance. [SQL Server backup checksums](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/enable-or-disable-backup-checksums-during-backup-or-restore-sql-server)

Local Terraform plans and Bicep snapshots exercise the placement in both modes. Run `python -m unittest discover -s sql-server` from the starter folder to verify the rehearsal generator and its path checks. A licensed Windows SQL Server environment with the actual ANF AD connection is required to establish effective SMB permissions, continuous availability and recoverability.
