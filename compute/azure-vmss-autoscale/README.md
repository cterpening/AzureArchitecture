# Azure VMSS Autoscale

Pattern #196 — Virtual Machine Scale Sets with CPU-based autoscaling for elastic compute.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Overview

Azure Virtual Machine Scale Sets (VMSS) provide elastic compute that auto-scales based on demand. This pattern deploys a Linux VMSS with Monitor autoscale rules (scale out at 75% CPU, scale in at 25%).

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | VMSS network |
| VMSS | `Microsoft.Compute/virtualMachineScaleSets` | Scale set |
| Autoscale Setting | `Microsoft.Insights/autoscaleSettings` | Scale rules |

## References

- [VMSS overview](https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/overview)

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.
