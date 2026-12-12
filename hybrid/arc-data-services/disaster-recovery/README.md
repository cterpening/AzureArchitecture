# Two-site Arc SQL Managed Instance recovery

Use two directly connected Arc data controllers and three Business Critical replicas at each site. The shared workflow provisions the instances, asks Arc to establish a distributed availability group and verifies a planned role change with a transaction over the application's stable SQL endpoint. [Architecture](https://learn.microsoft.com/en-us/azure/architecture/hybrid/arc-sql-managed-instance-disaster-recovery) · [Configure direct-mode failover](https://learn.microsoft.com/en-us/azure/azure-arc/data/managed-instance-disaster-recovery-cli)

## Prepare the two sites

1. Use one Azure subscription, two supported Arc-enabled Kubernetes clusters on independent infrastructure, two distinct custom locations and a private route between their mirroring services. Deploy the [Terraform or Bicep controller](../README.md) once per site. For Terraform use separate backend keys. For Bicep deploy into each site's resource group. Ensure the controllers and extensions are healthy and the two releases are compatible. Confirm enough nodes, CPU, memory and persistent storage for three replicas at each site. The backup storage class must support ReadWriteMany. Arrange three-replica anti-affinity and equivalent storage performance at the sites.
2. Start with [topology.example.json](topology.example.json). Copy the four fields from each Terraform `recovery_site` output or Bicep `recoverySite` output into its site entry. Use fresh instance names. Match resource and collation requirements across both sites. The secondary must be created explicitly with the disaster recovery license and have no user objects before seeding. Choose the primary's paid license in consultation with its owner. Use `async` for distant sites, or `sync` when measured latency and application requirements support it.
3. Use a private LoadBalancer implementation at both sites. Prepare per-site writer SQL endpoints, assign trusted server certificates and configure private DNS or a TCP router for the stable client endpoint. Each site certificate must cover the names used by its clients. Route writes only to the site confirmed primary by the database. Across sites the DNS/router owner must move traffic after the planned role change and allow caches to expire. Configure the credentials, certificates and role-aware routing before the drill. For this pilot SQL authentication is sufficient. Domain-based deployments also need a supported AD connector, replicated domain controllers and service accounts. [Arc security features](https://learn.microsoft.com/en-us/azure/azure-arc/data/managed-instance-features#rdbms-security)
4. Install Azure CLI with its compatible `arcdata` extension, Python 3 and PowerShell 7. Sign into the subscription with an identity allowed to read the controllers and custom locations and create the two managed instances and failover group. Use the public Azure ARM endpoint. Supply `AZDATA_PASSWORD` to instance creation through the operator's secret manager and supply the administrator name if prompted. Use an authorized SQL login for the pilot through `ARC_DR_SQL_USER` and `ARC_DR_SQL_PASSWORD`. Seeding preflight requires visibility into every database. The role probe requires permission to view local availability groups, their replica-state DMVs and server performance state for the installed SQL version. The database pilot requires creation of its database/table and read/write access to the marker rows. Scope the pilot to approved instances. [Managed instance CLI](https://learn.microsoft.com/en-us/cli/azure/sql/mi-arc) · [Failover group CLI](https://learn.microsoft.com/en-us/cli/azure/sql/instance-failover-group-arc)

## Create and seed

Run from this directory with a local copy of the topology. The loader checks that the two custom locations lead to different connected clusters. Each creation command requires its target name to be unused.

```powershell
python arc_dr.py create-primary ./topology.json
python arc_dr.py create-secondary ./topology.json
```

Confirm both instances are ready. Connect to each site-specific SQL address and use `SELECT SERVERPROPERTY('ServerName')` to set the corresponding `server` field in the topology to the observed SQL identity. Create the pilot database only on the primary. Keep the same marker for every step and retry of one drill.

```powershell
$t = Get-Content -Raw ./topology.json | ConvertFrom-Json
$marker = [guid]::NewGuid()
./Invoke-ClientProbe.ps1 -Phase Initialize -ClientEndpoint $t.clientEndpoint -ExpectedServer $t.primary.server -Marker $marker
python arc_dr.py join ./topology.json
```

The join checks both resources, original licenses, tiers, replica counts, existing group membership and the empty secondary. Direct-mode Arc configures both custom resources and exchanges the mirroring certificates. An interrupted create or join needs inspection of the existing resources. Running the setup commands against existing resources stops before changing them. Check the initial seed and both local replica sets before beginning the drill.

## Run the planned failover

Quiesce application writes for the drill. Coordinate the endpoint switch with the routing owner. Preserve the marker in the change record. The command verifies the configured partner and both healthy SQL roles, commits the marker through the client endpoint and requests a planned demotion of the current primary. Arc replicates pending transactions before changing roles. The command then opens a fresh encrypted client connection, requires the destination's server identity, reads the source marker, and writes and verifies the destination marker in the same database transaction.

```powershell
python arc_dr.py planned-failover ./topology.json --marker $marker --timeout 900
```

A stale route, unhealthy link or unexpected writer prevents a successful receipt. While the command polls, switch the private route when the new primary is serving. If the timeout expires after role change, correct routing and rerun with the original marker. When the roles have already changed the command verifies data and resumes without initiating another transition. Resume application traffic once the receipt contains two rows on the destination. For a prolonged role reversal, review the new active instance's billable license and approved failback plan. Record actual cutover and reconnect times from the live drill.

## Verify locally

```powershell
python -m unittest discover -s tests -v
python tests/sql_drill.py
```

The control-plane tests use ARM and role fixtures to check site identity, fresh seeding, allowed licenses, group creation, safe role change and repeat execution. The second test requires Docker with Linux containers, PowerShell 7 and two SQL Server Developer instances. It starts fresh engines, performs a checksummed full backup followed by a tail-log backup taken after the application's commit, fences and stops the original writer, restores the destination and changes the target behind one TCP address. The same PowerShell client proves the original marker survives and the new writer accepts a second transaction, including idempotent retries. Self-signed certificates are accepted only for this loopback fixture. The local transfer uses SQL backup and restore. Actual Arc availability-group seeding, mirroring certificates, production TLS/DNS, licensed capacity, SQL role evidence and observed recovery time require the two prepared sites.
