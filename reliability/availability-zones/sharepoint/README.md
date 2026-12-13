# Highly available SharePoint Server Subscription Edition farm

This companion provisions four private Windows Server 2022 VMs on two existing subnets. Each of two zones receives one Front-end with Distributed Cache host and one Application with Search host. A private Standard Load Balancer passes TCP 443 through to the web pair. Managed identities, VM boot diagnostics and load-balancer metrics support platform operations. The four VMs start with Windows installed. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/highly-available-sharepoint-farm) · [Supported MinRole topologies](https://learn.microsoft.com/en-us/sharepoint/install/planning-for-a-minrole-server-deployment-in-sharepoint-server)

Use a region with three availability zones, two distinct workload zones, existing NSG-protected routed subnets, private DNS, AD DS, a management path and an Azure Monitor workspace. Provide a reserved frontend IP on the web subnet. Permit clients to reach only the web frontend on 443. Allow Azure Load Balancer probes and the documented inter-server SharePoint, SQL, AD and management flows. Use a short prefix and pass the local administrator password through your secret store.

- **Terraform** uses [main.tf](main.tf) in this directory as its own root. Run `terraform init`, then a plan with the values illustrated in [placement.tftest.hcl](tests/placement.tftest.hcl) and your real network settings.
- **Bicep** deploys [main.bicep](main.bicep) at resource-group scope. Supply `prefix`, `webSubnetId`, `appSubnetId`, `frontendIp`, `adminUsername`, secure `adminPassword`, `logAnalyticsWorkspaceId` and optional `zones` and tags. Use `az deployment group what-if` before provisioning.
- **Licensed farm configuration** requires SharePoint Server Subscription Edition media, valid licenses, current approved patches, service accounts and SQL Server 2022 Enterprise on Windows. Join the four VMs to the domain. Install prerequisites and build the returned MinRole layout using the SharePoint configuration wizard or supported product cmdlets. Configure the search topology and replicas, HTTPS binding and certificate, alternate access mapping, service applications, domain authentication, and pilot site and library. Provision separate data disks for search, logs and caches according to measured requirements. The load balancer's TCP probe checks the TLS listener. Monitor the application separately.
- **Database availability** requires two distinct SQL instances, WSFC quorum, an Always On availability group, synchronous commit, a tested listener and appropriate backups. Use the listener as the pilot content database's configured data source. Follow Microsoft's per-database support matrix for other farm databases. Configure and test SQL TLS, DNS and read-only DMV access for the witness operator. [SQL support for Subscription Edition](https://learn.microsoft.com/en-us/sharepoint/install/software-requirements-for-database-servers-for-sharepoint-server-subscription-edition) · [SharePoint SQL availability groups](https://learn.microsoft.com/en-us/sharepoint/administration/configure-an-alwayson-availability-group)

## Planned SQL failover acceptance

Run the farm collector from the repository checkout so it can load the shared [SQL connection script](../../../scripts/New-SqlWitnessConnection.ps1).

Use a dedicated library and a Windows account with permission to contribute one pilot document. The farm administrator runs `Get-FarmWitness.ps1` in the SharePoint Management Shell before and after an independently approved, planned failover. The script reads the site's configured content database, records online MinRoles, queries SQL metadata through the same listener and confirms a primary with a synchronized secondary. The primary and secondary must have resynchronized when taking the second witness. Keep the library URL and listener constant.

```powershell
$site = 'https://sharepoint.example.test/sites/pilot'
$library = '/sites/pilot/Pilot Documents'
$run = [guid]::NewGuid()

# Farm shell, then the pilot Windows client with its normal signed-in identity.
.\Get-FarmWitness.ps1 -Site $site -SqlListener 'sp-ag.example.test' -OutFile before.json
.\Test-FarmDocument.ps1 Capture -Site $site -Library $library -RunId $run -Witness before.json -Receipt document.json

# After the DBA completes the planned role transition and replicas synchronize.
.\Get-FarmWitness.ps1 -Site $site -SqlListener 'sp-ag.example.test' -OutFile after.json
.\Test-FarmDocument.ps1 Verify -Site $site -Library $library -RunId $run -Witness after.json -Receipt document.json
```

Capture adds a unique document with overwrite disabled, then downloads it through the public SharePoint REST interface. Verify requires a different SQL primary, the original farm, database group, document unique ID, URL and SHA-256. Both probes use Windows credentials over HTTPS. Retain the receipt, witness files, DBA change record, farm build, search availability and independent browser read. Delete the pilot document through the library only after approval. [SharePoint file REST operations](https://learn.microsoft.com/en-us/sharepoint/dev/sp-add-ins/working-with-folders-and-files-with-rest)

## Local checks

Run `../../../scripts/tests/Test-SqlWitnessConnection.ps1` to exercise the listener connection settings using the installed .NET SQL client.

Run `terraform test` after initialization, `python tests/test_infrastructure.py --bicep <bicep-cli>` and `python -m unittest discover -s tests -p test_farm.py -v` with PowerShell 7 installed. The fixture persists the file and its identity across separate local HTTP server processes and exercises the original PowerShell probe, including rejection of an unchanged primary and corrupted bytes. These offline checks cover placement and the acceptance protocol. Installing the licensed farm, observing a real SQL role transition, checking service and search continuity, and measuring downtime require an authorized site.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $72.19 | $2,195.84 | $26,350.08 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
