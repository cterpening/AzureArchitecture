# Azure Route Server

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

Pattern #198 — Dynamic routing between NVAs and Azure VNets using Azure Route Server.

## Overview

Azure Route Server simplifies dynamic routing between network virtual appliances (NVAs) and Azure virtual networks using BGP. This pattern deploys Route Server in a dedicated subnet.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| VNet | `Microsoft.Network/virtualNetworks` | Network |
| RouteServerSubnet | Subnet | Required dedicated subnet |
| Public IP | `Microsoft.Network/publicIPAddresses` | Route Server endpoint |
| Route Server | `Microsoft.Network/routeServers` | BGP routing hub |

## References

- [Azure Route Server overview](https://learn.microsoft.com/en-us/azure/route-server/overview)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-ptn-network-routeserver 0.1.6](https://registry.terraform.io/modules/Azure/avm-ptn-network-routeserver/azurerm/0.1.6). After initialization, run `python scripts/avm_terraform_plans.py networking/azure-route-server/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** All 14 published Virtual Hub releases require a Virtual WAN resource ID and address prefix. The original Azure Route Server deploys a standalone virtual hub without either. The registry Route Server pattern is Terraform-only. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/network/virtual-hub/0.5.1/avm/res/network/virtual-hub/main.bicep) · [Source 2](https://mcr.microsoft.com/v2/bicep/avm/res/network/virtual-hub/tags/list)

## Redundant routed appliances

The [regional appliance companion](routed-appliances/README.md) connects two independently zoned FRRouting and WireGuard nodes to Route Server, with a tested two-region SD-WAN option. The base Bicep template binds the Route Server IP configuration to its dedicated subnet and Standard public IP.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.12 | $3.65 | $43.80 |
| Including example usage | $0.57 | $17.45 | $209.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
