# Azure HPC Cache

Pattern #197 — High-throughput NFS caching for HPC workloads with Azure HPC Cache.

## Overview

Azure HPC Cache accelerates file access for compute-intensive workloads by caching NFS data in Azure. This pattern deploys an HPC Cache (Standard_2G, 3TB) in a dedicated subnet.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | Cache network |
| HPC Cache | `Microsoft.StorageCache/caches` | NFS cache |

## References

- [Azure HPC Cache overview](https://learn.microsoft.com/en-us/azure/hpc-cache/hpc-cache-overview)
