# Architecture — Azure Elastic SAN

## Overview

Azure Elastic SAN is a cloud-native, fully managed block storage service that consolidates storage for multiple workloads under a single appliance. It exposes volumes over iSCSI, supporting VMs, AKS (via Azure Container Storage), and VMware workloads, while providing SAN-like features (thin provisioning, snapshots) at cloud scale.

## Architecture Diagram

```
┌────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-elastic-san-dev                            │
│                                                                │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │  Elastic SAN: esan-elastic-san-dev                       │  │
│  │  SKU: Premium_LRS | Base: 1 TiB                         │  │
│  │                                                          │  │
│  │  ┌────────────────────────────────────────────────────┐  │  │
│  │  │  Volume Group: esan-vg-dev                         │  │  │
│  │  │  Protocol: iSCSI                                   │  │  │
│  │  │  Encryption: Platform-managed key                  │  │  │
│  │  │                                                    │  │  │
│  │  │  ┌──────────────────────────────────────────────┐  │  │  │
│  │  │  │  Volume: esan-vol-dev  (256 GiB)             │  │  │  │
│  │  │  │  iSCSI target endpoint                       │  │  │  │
│  │  │  └──────────────────────────────────────────────┘  │  │  │
│  │  └────────────────────────────────────────────────────┘  │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────┘
         │ iSCSI
         ├──────────► Azure VMs
         ├──────────► AKS (via Azure Container Storage)
         └──────────► VMware (via AVS)
```

## Components

### Elastic SAN
- Consolidated block storage appliance
- Base capacity: 1 TiB (scales to hundreds of TiB)
- `Premium_LRS` — sub-ms latency, local redundancy
- Thin-provisioned: volumes can exceed provisioned base capacity if `extended_size` added

### Volume Group
- Namespace for volumes — logical isolation boundary
- Configures shared protocol (iSCSI) and encryption settings
- Supports network ACLs (VNet rules) for access control

### Volume
- Individual iSCSI LUN exposed to consumers
- 256 GiB (scalable up to the SAN capacity)

## Security Controls

| Control | Implementation |
|---|---|
| Encryption at rest | Platform-managed key (CMK upgradeable) |
| Network access | VNet rules on volume group |
| Identity | Azure RBAC on SAN resource |
| Protocol | iSCSI (mutual CHAP authentication) |

## References

- [Azure Elastic SAN overview](https://learn.microsoft.com/en-us/azure/storage/elastic-san/elastic-san-introduction)
- [Elastic SAN with AKS](https://learn.microsoft.com/en-us/azure/storage/container-storage/use-container-storage-with-elastic-san)
- [Elastic SAN networking](https://learn.microsoft.com/en-us/azure/storage/elastic-san/elastic-san-networking)
