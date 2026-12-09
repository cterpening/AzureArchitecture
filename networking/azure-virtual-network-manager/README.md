# Azure Virtual Network Manager

Pattern #199 — Centralized VNet governance and connectivity with Azure Virtual Network Manager.

## Overview

Azure Virtual Network Manager provides centralized management of virtual networks with network groups, connectivity configurations, and security admin rules. This pattern deploys a Network Manager scoped to a subscription.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Network Manager | `Microsoft.Network/networkManagers` | VNet governance hub |

## References

- [Azure Virtual Network Manager overview](https://learn.microsoft.com/en-us/azure/virtual-network-manager/overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-networkmanager 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-networkmanager/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
