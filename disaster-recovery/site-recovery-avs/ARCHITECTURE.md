# Architecture — Azure Site Recovery for AVS

## Overview

Azure Site Recovery (ASR) combined with VMware Site Recovery Manager (SRM) provides business continuity for Azure VMware Solution workloads. On a disaster event, ASR replicates VMware VMs from the primary AVS private cloud to a secondary Azure region, enabling automated failover orchestration.

## Architecture Diagram

```
┌──────────────────────────────────────────┐     ┌────────────────────────────────────────────┐
│  Primary Region (East US)                │     │  Secondary / DR Region (West US 2)         │
│                                          │     │                                            │
│  source fabric                  │     │  recovery fabric                  │
│  ┌──────────────────────────────────┐    │     │  ┌──────────────────────────────────────┐  │
│  │  AVS Private Cloud               │    │     │  │  Recovery Services Vault             │  │
│  │  (VMware vSphere + NSX-T)        │    │     │  │  rsv-asr-avs-dev                     │  │
│  │  SRM Appliance (vSphere plugin)  │────┼─────┼─►│  ASR Replication Policy              │  │
│  └──────────────────────────────────┘    │     │  │  Fabric: fabric-primary-dev          │  │
│                                          │     │  │  Fabric: fabric-secondary-dev        │  │
│  ASR Mobility Agent on each VM           │     │  │  Protection Container Mapping        │  │
│  Replicates to Secondary via HTTPS       │     │  └──────────────────────────────────────┘  │
└──────────────────────────────────────────┘     └────────────────────────────────────────────┘
                                                               │ On failover
                                                               ▼
                                                     AVS Private Cloud (DR)
                                                     (Separate AVS in westus2)
```

The native Terraform and AVM Terraform configurations deploy the recovery infrastructure into one resource group. Each fabric records the region it represents.

## Components

### Recovery Services Vault (Secondary Region)
- Hosts ASR configuration — fabrics, policies, protection items
- Located in DR region; ASR manages replication state

### Replication Policy
- **App-consistent snapshot**: every 60 minutes (VSS / quiesce)
- **Crash-consistent snapshot**: every 5 minutes
- **Recovery point history**: 24 hours (1440 minutes)

### Site Recovery Fabrics
- `fabric-primary` — maps to the source (East US) infrastructure
- `fabric-secondary` — maps to the DR target (West US 2) infrastructure

### Protection Container Mapping
- Binds source container → target container with the replication policy
- Individual VMs are registered to the mapping via SRM

## Failover Types

| Type | RTO | RPO | Use Case |
|---|---|---|---|
| Test failover | Minutes | Last RP | DR drills without impact |
| Planned failover | Minutes | Near-zero | Scheduled migration |
| Unplanned failover | Minutes | Last RP (≤5 min) | Actual disaster |

## Security Controls

| Control | Implementation |
|---|---|
| Identity | System-assigned MSI on RSV |
| Soft delete | Enabled on RSV |
| Replication encryption | HTTPS in-flight; ADE at rest in DR |
| RBAC | Site Recovery Contributor role |

## References

- [ASR for AVS](https://learn.microsoft.com/en-us/azure/site-recovery/avs-tutorial-prepare-azure)
- [VMware SRM with ASR](https://learn.microsoft.com/en-us/azure/site-recovery/vmware-azure-tutorial)
- [ASR replication policies](https://learn.microsoft.com/en-us/azure/site-recovery/vmware-azure-set-up-replication)
