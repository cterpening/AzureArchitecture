# Azure HPC Cache

Pattern #197 — High-throughput NFS caching for HPC workloads with Azure HPC Cache.

## Overview

Microsoft retired Azure HPC Cache on September 30, 2025. This historical example describes a Standard_2G, 3 TB cache for NFS data in a dedicated subnet. [Microsoft lifecycle announcement and migration guidance](https://learn.microsoft.com/lifecycle/announcements/azure-products-retirement-september-2025)

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | Cache network |
| HPC Cache | `Microsoft.StorageCache/caches` | NFS cache |

## References

- [Azure HPC Cache overview](https://learn.microsoft.com/en-us/azure/hpc-cache/hpc-cache-overview)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageCache/caches.

**Terraform.** The original deploys Microsoft.StorageCache/caches. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.
