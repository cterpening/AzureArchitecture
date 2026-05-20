# Architecture Notes — SAP on Azure

## SAP Landscape Components

### ASCS (ABAP Central Services)

The ASCS instance hosts the message server and enqueue server. In HA configurations:
- Two VMs in an availability set with a PPG
- Standard ILB with `enable_floating_ip = true` provides the virtual IP
- Pacemaker cluster monitors ASCS and can fail over to the ERS (Enqueue Replication Server) on node 1

### ERS (Enqueue Replication Server)

The ERS runs on the second ASCS node and replicates the lock table. When `enable_ha = true`, both ASCS VMs host either ASCS or ERS in a Pacemaker-managed cluster.

### Application Servers (PAS/AAS)

Stateless; multiple instances possible. They communicate with ASCS via the ILB VIP and with HANA via the HANA ILB VIP.

### SAP HANA

In-memory database. Production requires M-series VMs for NUMA-optimized memory performance. The HA pair uses HANA System Replication (HSR) in synchronous mode with Pacemaker auto-failover.

## Networking Architecture

### 5-Subnet Design

| Subnet | Purpose | NSG |
|---|---|---|
| `snet-app` | ASCS, ERS, Application Servers | Deny-all + allow SSH from mgmt, SAP ports intra-subnet |
| `snet-db` | HANA VMs | Deny-all + allow SSH from mgmt, HANA ports from app, HANA replication intra-subnet |
| `snet-mgmt` | Jump servers / administration | Deny-all default |
| `snet-anf` | ANF delegated subnet | No NSG (ANF requirement) |
| `AzureBastionSubnet` | Azure Bastion (optional) | Azure-managed |

### SAP Port Conventions

| Service | Ports |
|---|---|
| ASCS message server | 3600 + `<inst_num>` |
| ASCS enqueue server | 3200 + `<inst_num>` |
| HANA SQL/MDX | 30013 + `<tenant>` |
| HANA internal | 30015, 40000-40099 (HSR) |
| HA probe (ASCS) | 62100 + `<inst_num>` |
| HA probe (HANA) | 62503 |

## High Availability Design

### Internal Load Balancer Pattern

SAP HA on Azure requires a Standard ILB with:
1. `enable_floating_ip = true` — allows Pacemaker to move the VIP to the active node
2. HA ports rule (`protocol = All, port = 0`) — passes all traffic through without port filtering
3. TCP health probe on the SAP-standard probe port — Pacemaker opens/closes this port as part of resource start/stop

This is different from internet-facing LBs and is specifically required for SAP Pacemaker clusters to work correctly.

### STONITH Fencing

Azure fence agent (`fence_azure_arm`) is the recommended STONITH device. It requires:
- A service principal or managed identity with `Virtual Machine Contributor` role
- The `fence_azure_arm` package installed on cluster nodes

This is **not automated** by this Terraform — it must be configured post-deployment.

## HANA Disk Layout

| Mount Point | LUN | Disk Type | Size | Caching |
|---|---|---|---|---|
| OS (`/`) | OS disk | Premium_LRS | 256 GB | ReadWrite |
| `/hana/data` | 0 | Premium_LRS | 512 GB | None |
| `/hana/log` | 1 | Premium_LRS | 256 GB | None |
| `/hana/shared` | 2 | Premium_LRS | 256 GB | ReadOnly |
| `/hana/backup` | 3 | Standard_LRS | 1024 GB | None |

- `/hana/data` and `/hana/log` use `None` caching per SAP note 2782426
- `/hana/shared` uses `ReadOnly` caching (read-dominant workload)
- Backup disk uses `Standard_LRS` to reduce cost; not a hot path

## Azure NetApp Files (ANF)

When `enable_anf = true`, four NFS v4.1 volumes are deployed:
- `sapmnt-<sid>` — SAP transport and profile directory (100 GB)
- `hana-data-<sid>` — Alternative to managed disk for HANA data (size matches disk variable)
- `hana-log-<sid>` — Alternative to managed disk for HANA log
- `hana-shared-<sid>` — HANA shared directory

**Note**: When using ANF for HANA, the corresponding managed disk attachments should be removed or not provisioned. The current implementation deploys both; the operator should choose one approach.

ANF requires:
- A dedicated delegated subnet (`Microsoft.NetApp/volumes`)
- ANF resource provider registered in the subscription
- No NSG on the ANF subnet (Azure requirement)

## Proximity Placement Groups

All three tiers (ASCS, App, HANA) share a single PPG. This:
- Guarantees all VMs land in the same data center rack cluster
- Minimizes network latency between tiers (critical for SAP HANA Direct Memory Access patterns)
- May constrain VM resizing — remove PPG association if resizing to an unavailable series

## VM Image

SUSE SLES for SAP 15 SP5 (`gen2` SKU) is used as the default. This image:
- Is SAP-certified for production workloads on Azure
- Includes SAP-specific kernel parameters and package configurations
- Supports Azure fence agent and SAP host agent integration

For RHEL-based deployments, change the `source_image_reference` to `RedHat/RHEL-SAP-HA/8.6/latest`.
