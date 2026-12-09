# Azure HPC Cache

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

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

## Terraform provider upgrade

This starter pins AzureRM 4.58.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. AzureRM 5 removed `azurerm_hpc_cache`. Keep the 4.58.0 pin while managing an existing cache. [AzureRM upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/guides/5.0-upgrade-guide) [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageCache/caches.

**Terraform.** The original deploys Microsoft.StorageCache/caches. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.
