# Azure CycleCloud

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #195 — HPC cluster orchestration with Azure CycleCloud and auto-scaling compute nodes.

## Overview

Azure CycleCloud provides flexible HPC cluster management with auto-scaling. It supports PBS, Slurm, Grid Engine, and LSF schedulers. This pattern deploys the supporting infrastructure (VNet, storage locker) for CycleCloud.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Storage Account | `Microsoft.Storage/storageAccounts` | CycleCloud locker |
| VNet | `Microsoft.Network/virtualNetworks` | Cluster network |

## Post-Deploy

CycleCloud server VM is deployed from the Azure Marketplace image. After deployment, configure clusters via the CycleCloud web UI or REST API.

## References

- [Azure CycleCloud overview](https://learn.microsoft.com/en-us/azure/cyclecloud/overview)

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `Transaction` through `enabled_metric`. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The Bicep entry creates only a storage account and VNet. It does not deploy a CycleCloud scheduler VM. Replacing either dependency would not create a scheduler-module implementation.

**Terraform.** The original deploys only the locker storage and networking. No CycleCloud scheduler VM is declared, so substituting a VM module would add a new workload.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
