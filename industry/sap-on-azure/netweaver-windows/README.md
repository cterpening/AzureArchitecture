# Windows SAP NetWeaver with SQL Server

This companion places ASCS/ERS, two application servers and a SQL Server availability group on six private Windows VMs. Each pair spans two Azure availability zones. The listeners and guest verification target an existing NetWeaver deployment or a licensed pilot. Microsoft recommends evaluating the transition path for new projects. [Windows reference architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/sap/sap-netweaver)

| Role | Placement and service |
| --- | --- |
| Central Services | Two Windows nodes share an internal Standard Load Balancer. The ASCS 00 and ERS 01 frontends have independent floating HA Ports rules and TCP probes on 62000 and 62001. Configure the corresponding WSFC IP resources on the guests. |
| Application | Two Windows application hosts use the private application subnet. Both register with the SAP message server. |
| Database | Two Windows SQL Server VMs use a separate database subnet. Each has a data disk on LUN 0 and a log disk on LUN 1. The AG listener uses a separate private load balancer, TCP 1433 and guest probe 59999. Both load balancers send platform metrics to the supplied workspace. |

## Deploy the infrastructure

1. Supply the existing resource group, two private subnets, a Log Analytics workspace and three unused static frontend addresses. The subnets need AD DS and DNS reachability, backup, domain time and private management. Permit Azure Load Balancer probes and the site-approved SAP, SMB3 and SQL ports in the correct network and guest firewalls. The parent [SAP internet deployment](../internet-connectivity/README.md) covers Web Dispatcher and controlled internet access.
2. Provide a versioned generalized Windows gallery image and a certified VM size for each tier. Provide SQL licensing, approved disk sizes, a domain-joined management host, separate cluster quorum witnesses, and a supported zone-redundant SMB share for SAP global files with domain ACLs. The gallery image must support Azure provisioning for the Windows administrator. Supply the password through a secure deployment parameter or protected Terraform input. Protect Terraform state.
3. Run `terraform init`, review `terraform plan` and apply in [terraform](terraform/). [Test inputs](terraform/tests/site.json) show the shape. For [Bicep](bicep/main.bicep), supply `layout` and `profiles` in the same shape. Use `adminUsername`, `adminPassword`, `logAnalyticsWorkspaceId` and `sqlDiskGiB` as the Bicep parameter names. Run a resource-group what-if before deployment.
4. Domain-join the hosts. Prepare independent WSFCs, quorum and the SAP global share. Install the entitled SAP and SQL releases, configure the two SAP virtual hostnames and SQL AG listener DNS, and configure synchronous SQL replication with the required backup and recovery strategy. Align the listener probe ports and SQL cluster IP settings with the infrastructure. Verify SAP-supported Windows, DB, image, disk and VM combinations for the selected region and release. [Microsoft WSFC installation](https://learn.microsoft.com/en-us/azure/sap/workloads/sap-high-availability-installation-wsfc-shared-disk) · [SQL Server AG listener on Azure VMs](https://learn.microsoft.com/en-us/azure/azure-sql/virtual-machines/windows/availability-group-load-balancer-portal-configure)

## Verify a planned transition

Make a private copy of [site.example.json](site.example.json). Enter the actual SID, WSFC group and node names, discovery host, SAP instance names and features, SQL AG listener and replica names, SAP database and UNC profile. Use a management account with read access to the cluster, profile and database replica metadata. Install FailoverClusters PowerShell, a trusted SAPControl client and the site certificates for SAPControl and SQL Server. The pilot expects two synchronous default SQL instances and ENSA2 central services.

Run the collector before the change. Have the SAP and database operators carry out their approved transition and restore healthy redundancy. Run the collector again and compare. For separate exercises, select `ASCS` or `SQL`. Each receipt uses a new output path and contains the shared profile digest. The output includes cluster and replica identifiers; store it with the pilot evidence.

```powershell
./Get-NetWeaverWitness.ps1 -SiteFile site.json -SapControl $sapControl -OutFile before.json
# Operators perform the approved role transitions and confirm synchronization.
./Get-NetWeaverWitness.ps1 -SiteFile site.json -SapControl $sapControl -OutFile after.json
./Compare-NetWeaverWitness.ps1 -Before before.json -After after.json -Transition Both
```

The collector requires two distinct healthy application hosts and separate ASCS and ERS cluster owners after redundancy is restored. It checks the shared profile SID and hash and the SQL AG and database identities on the listener. Run the collector from the checkout so it can load the shared SQL connection script. The comparison checks role movement. Confirm an authorized application transaction through the SAP client, reopen it after failover, and retain client-side timing for user-visible recovery. Capture intervals also include operator time. [SQL connection script](../../../scripts/New-SqlWitnessConnection.ps1) · [SAP instance discovery fields](https://userapps.support.sap.com/sap/support/knowledge/en/2492751)

## Local verification

Run `../../../scripts/tests/Test-SqlWitnessConnection.ps1` to verify the listener, database, Windows authentication and TLS settings without contacting SQL Server.

Run `terraform test` from the initialized Terraform directory. From this directory, run `python tests/test_infrastructure.py --bicep bicep` for the Windows topology and rejected inputs. The following test starts a network-isolated Samba server, rereads its shared profile after a server restart, changes the file and checks that the changed digest fails. SAP and WSFC/SQL role records in this test are fixtures. A licensed SAP/WSFC/AG deployment is required to observe actual instance discovery, role moves and transaction recovery.

```powershell
$image = 'netweaver-smb-test'
docker build -t $image -f ../../../compute/azure-virtual-desktop/bcdr/tests/Dockerfile.smb ../../../compute/azure-virtual-desktop/bcdr/tests
./tests/Test-Recovery.ps1 -SmbImage $image
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.75 | $205.46 | $2,465.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
