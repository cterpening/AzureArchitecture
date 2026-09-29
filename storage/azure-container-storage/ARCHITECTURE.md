# Architecture — Azure Container Storage

## Overview

Azure Container Storage is a cloud-based volume management service built specifically for containers. It integrates with AKS to provide high-throughput, low-latency persistent volumes backed by local NVMe, Azure Disks, or Azure Elastic SAN. It replaces the need for third-party CSI plugins (e.g., OpenEBS) with a first-party, managed alternative.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│  Resource Group: rg-container-storage-dev                   │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐  │
│  │  AKS Cluster: aks-container-storage-dev               │  │
│  │  Node pool: Standard_L8s_v3 (NVMe local disks) x3    │  │
│  │                                                       │  │
│  │  ┌─────────────────────────────────────────────────┐  │  │
│  │  │  Azure Container Storage Extension              │  │  │
│  │  │  (microsoft.azurecontainerstorage)              │  │  │
│  │  │                                                 │  │  │
│  │  │  Storage Pools:                                 │  │  │
│  │  │  ┌─────────────┐ ┌──────────────┐ ┌─────────┐  │  │  │
│  │  │  │  Ephemeral  │ │ Azure Disks  │ │ Elastic │  │  │  │
│  │  │  │  NVMe       │ │ (Premium SSD)│ │   SAN   │  │  │  │
│  │  │  └─────────────┘ └──────────────┘ └─────────┘  │  │  │
│  │  │                                                 │  │  │
│  │  │  → Kubernetes StorageClass objects              │  │  │
│  │  │  → PersistentVolumeClaims (dynamic)             │  │  │
│  │  └─────────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Storage Pool Types

| Type | Backing | Latency | Use Case |
|---|---|---|---|
| Ephemeral NVMe | Local NVMe on L-series VMs | Sub-millisecond | Databases, AI training |
| Azure Disks | Managed Premium/Ultra SSD | Low | Persistent stateful apps |
| Azure Elastic SAN | Block storage SAN | Low | Multi-volume workloads |

## Components

### AKS Cluster
- `Standard_L8s_v3` nodes provide local NVMe SSDs required for ephemeral storage pools
- 3-node system pool for HA

### Azure Container Storage Extension
- Installed as a Kubernetes extension on the AKS cluster
- Creates `StorageClass` objects (e.g., `acstor-ephemeraldisk-nvme`, `acstor-azuredisk`)
- Workloads use standard PVC claims — no change to application code needed

## Security Controls

| Control | Implementation |
|---|---|
| Identity | System-assigned MSI on AKS |
| Volume encryption | ADE for Azure Disks-backed pools |
| RBAC | Kubernetes RBAC on namespaces |
| Node isolation | Taint/toleration for storage-optimized nodes |

## References

- [Azure Container Storage overview](https://learn.microsoft.com/en-us/azure/storage/container-storage/container-storage-introduction)
- [Azure Container Storage + AKS](https://learn.microsoft.com/en-us/azure/storage/container-storage/use-container-storage-with-managed-disks)
- [L-series VM NVMe](https://learn.microsoft.com/en-us/azure/virtual-machines/lsv3-series)
