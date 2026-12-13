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

This starter pins AzureRM 4.58.0 so Terraform can still validate the historical cache resource and its `AllMetrics` diagnostic setting. AzureRM 5 removed `azurerm_hpc_cache`. From this directory, run `terraform -chdir=terraform init -backend=false` and `terraform -chdir=terraform validate` to check the configuration locally. [AzureRM upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/guides/5.0-upgrade-guide)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.StorageCache/caches.

**Terraform.** The original deploys Microsoft.StorageCache/caches. The pinned Terraform resource and pattern indexes have no published module confirmed for this workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
