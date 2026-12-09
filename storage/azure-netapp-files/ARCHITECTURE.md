# Architecture: Azure NetApp Files

## Design Decisions

### Service Level Selection
Three tiers are available — Standard (16 MiB/s per TiB), Premium (64 MiB/s per TiB), Ultra (128 MiB/s per TiB). Standard is appropriate for general file shares; Premium/Ultra suit SAP HANA, Oracle, and HPC workloads.

### Subnet Delegation
Azure NetApp Files requires exclusive subnet delegation (`Microsoft.Netapp/volumes`). No other resource types may be deployed to this subnet.

### Capacity Pool vs. Volume Sizing
- **Pool**: provisioned in TiB (minimum 4 TiB), billed at the pool level regardless of volume usage.
- **Volume**: quota enforced in GiB up to pool capacity. Multiple volumes can share one pool.

### Protocol Support
This implementation uses NFSv3 for broad Linux client compatibility. Production workloads should evaluate NFSv4.1 (supports Kerberos, numeric IDs, ACLs) or SMB 3.x for Windows file shares.

## Component Diagram

```
┌─────────────────────────────────────────────────────────┐
│ Virtual Network (vnet-netapp-dev)                        │
│                                                          │
│  ┌────────────────────────────────────────────────────┐  │
│  │ Delegated Subnet (snet-netapp-netapp-dev)          │  │
│  │  delegation: Microsoft.Netapp/volumes              │  │
│  └───────────────────┬────────────────────────────────┘  │
│                      │ Mount IPs injected by ANF          │
│  ┌───────────────────▼────────────────────────────────┐  │
│  │ ANF Account (anf-netapp-dev)                       │  │
│  │  └─ Capacity Pool (pool-netapp-dev)                │  │
│  │      service_level = Standard | Premium | Ultra    │  │
│  │      size_in_tb = 4                                │  │
│  │      └─ Volume (vol-netapp-dev)                    │  │
│  │          protocols = [NFSv3]                       │  │
│  │          storage_quota_in_gb = 100                 │  │
│  └────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## Data Flow

1. Client VMs or AKS pods in the same (or peered) VNet mount the ANF volume over NFS.
2. NFS traffic traverses the delegated subnet via mount target IPs injected by ANF.
3. Azure NetApp Files hardware handles I/O — no Azure VM storage path involved.
4. Snapshots captured by snapshot policies land in the same volume namespace (`.snapshot/`).
5. Cross-region replication (if configured) asynchronously replicates changed blocks to a secondary volume.

## Security Architecture

| Control | Implementation |
|---|---|
| Network isolation | Dedicated delegated subnet; NSG applied post-deploy |
| Encryption at rest | AES-256 (platform-managed, always on) |
| Encryption in transit | NFSv4.1 with Kerberos *or* SMB encryption (optional) |
| Identity | AD/LDAP integration for POSIX UID/GID and SMB auth |
| CAF tagging | All 6 mandatory tags applied |

## Scalability

- Scale pool size live (up in 1 TiB increments, no downtime).
- Add volumes within the pool up to pool capacity.
- Move volumes between pools (service level change) with zero downtime.

## High Availability / DR

- ANF is zone-redundant within supported regions (preview).
- Cross-region replication provides async DR with configurable RPO.
- Snapshots every hour provide RTO of minutes for accidental deletion.

## Object API and analytics

```mermaid
flowchart LR
    App["NFS producer on approved CIDR"] -->|NFSv3 read/write with root squashing| Folder["Published volume directory"]
    Bucket["Read-only S3-compatible bucket"] -->|Non-root Unix UID/GID| Folder
    Lake["Fabric Lakehouse Files shortcut"] --> Gateway["Existing Windows data gateway"]
    Gateway -->|TLS and S3 credentials| Bucket
    ANF["Azure NetApp Files service"] -->|Certificate retrieval and credential storage| Vault["Operator-owned Key Vault"]
```

The storage owner manages file permissions and the bucket. The Fabric team operates the gateway, connection and lakehouse shortcut. The same source files serve both paths. [Preview, validation and cleanup](OBJECT_ACCESS.md)
