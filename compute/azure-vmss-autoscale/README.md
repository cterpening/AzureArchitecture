# Azure VMSS Autoscale

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-insights-autoscalesetting 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-insights-autoscalesetting/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/azure-vmss-autoscale/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/compute/virtual-machine-scale-set 0.12.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/compute/virtual-machine-scale-set/0.12.0/avm/res/compute/virtual-machine-scale-set). The VMSS module uses Uniform orchestration and preserves the original health-extension and repair settings. Its scale-set defaults explicitly use regular priority, the standard scale-in rule and one platform fault domain. The snapshot resolves only the synthetic administrator username from the already built module.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |
| Including example usage | $5.06 | $153.96 | $1,847.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
