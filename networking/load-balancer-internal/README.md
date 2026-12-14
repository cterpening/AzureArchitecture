# Azure Load Balancer Internal

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #178 — Internal (private) Standard Load Balancer for backend tier traffic distribution.

## Overview

Azure Internal Load Balancer distributes traffic within a virtual network without exposing a public IP. This pattern deploys a Standard ILB with backend pool, health probe, and load balancing rule.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| VNet | `Microsoft.Network/virtualNetworks` | Network |
| Internal LB | `Microsoft.Network/loadBalancers` | Traffic distribution |
| Backend Pool | LB component | Target VMs/VMSS |
| Health Probe | LB component | TCP port 80 |
| LB Rule | LB component | Port 80 forwarding |

## References

- [Azure Load Balancer overview](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-overview)
- [Internal Load Balancer](https://learn.microsoft.com/en-us/azure/load-balancer/load-balancer-internal-overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-loadbalancer 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-network-loadbalancer/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/load-balancer-internal/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/load-balancer 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/load-balancer/0.8.0/avm/res/network/load-balancer). The load balancer module preserves the original frontend placement and backend pool identifiers. Probes and load-balancing rules explicitly request the standard service defaults where the original omitted them.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.60 | $18.25 | $219.00 |
| Including example usage | $1.05 | $32.05 | $384.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
