# Azure Virtual Network Manager

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/azure-virtual-network-manager/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/network-manager 0.6.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/network-manager/0.6.1/avm/res/network/network-manager).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
