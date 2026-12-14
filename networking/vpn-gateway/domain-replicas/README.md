# Extend an existing AD domain across a private connection

Deploy two writable Windows Server replicas in separate availability zones. Each VM uses a static private address and a persistent OS disk. A dedicated managed disk at LUN 0 holds the directory database, logs and SYSVOL with host caching disabled. The templates send VM platform metrics to an existing Log Analytics workspace. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/identity/adds-extend-domain)

## Prepare the site

Use an existing forest, a routed VPN or ExpressRoute circuit, and a dedicated AD subnet with an NSG. Verify private reachability in both directions for the organization's approved AD DS, DNS, Kerberos, time and replication traffic. Allow administration from the designated private management path. The subscription must support the VM size and both zones in the chosen region. Reserve two distinct, available subnet addresses. Create the Azure AD replication site and subnet mapping in the existing forest and confirm the site link and its schedule. Verify the source controller is healthy and that protected system-state backups are available.

Deploy [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep) into a dedicated resource group. Supply the existing subnet and Log Analytics workspace IDs, region, owner, cost center, environment, two addresses and the existing forest DNS servers. Use a protected input for the bootstrap password and restrict access to any Terraform state. Leave `serve_dns` or `serveDns` at its default of false for the first deployment.

## Promote and verify

1. On the first guest, identify the newly attached LUN 0 disk in Windows, confirm its unique ID and prepare an NTFS volume on a persistent drive letter. Repeat on the other guest during its turn. Reserve the Azure temporary disk for temporary data.
2. In elevated PowerShell on the first guest, run [Promote-Replica.ps1](Promote-Replica.ps1) with the existing forest, the AD site, the source controller FQDN and the prepared data disk. Supply delegated promotion credentials and the DSRM password through the interactive prompts. Store the recovery credential in the organization's approved vault.

   ```powershell
   .\Promote-Replica.ps1 -DomainName $domain -SiteName $site -SourceController $sourceDc -DirectoryDrive $drive -ExpectedDiskUniqueId $diskId -JoinCredential (Get-Credential) -RestoreModePassword (Read-Host -AsSecureString 'DSRM password')
   ```

3. Restart the first guest. Verify its site and global catalog with `Get-ADDomainController`, advertising and DNS with `dcdiag /test:Advertising /test:DNS`, and inbound replication with `repadmin /showrepl`. Repeat on the second guest once the first is healthy. Confirm that both replicas advertise the site-specific LDAP SRV record and receive a newly created pilot directory object.
4. Apply the same templates with `serve_dns=true` or `serveDns=true`. Each controller prefers its peer, then itself, then an existing resolver. Configure the pilot client network's DNS to use both Azure replicas. Renew guest settings according to your change procedure and verify name resolution and site selection with `nltest /dsgetsite`.
5. During an approved pilot, isolate the test client and a healthy replica from the source and the other replica. Verify private DNS and obtain a **fresh** Kerberos ticket for a pilot service. Record the serving controller and the result of an authenticated directory read. Restore connectivity, make an approved test change on the Azure side and verify the object on premises after replication. Record replication convergence before returning to normal routing.

## Run the local exercise

From this directory, build the lab image and run the drill. Python starts a disposable Samba forest and two site-specific replicas on a private Docker network. All test credentials are generated per run. The client obtains a new Kerberos service ticket and makes an LDAP query after the origin and first replica go offline. A new group created on the surviving replica returns to the origin after reconnection. [Samba container SYSVOL configuration](https://lists.samba.org/archive/samba-technical/2022-June/137433.html)

```sh
docker build -t hybrid-directory-lab:local -f tests/Dockerfile tests
python tests/verify.py
python tests/check_graph.py --bicep bicep
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
```

The local exercise covers AD protocol behavior and both infrastructure graphs. Windows Server promotion, Azure networking, system-state backup and recovery, and cross-site convergence on the organization's actual schedule require an authorized pilot.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity only · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $9.63 | $293.04 | $3,516.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
