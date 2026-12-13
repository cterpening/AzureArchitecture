# Azure Private Link Service

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Private Link Service exposes a provider's internal load-balanced service to consumers in other VNets/subscriptions without traversing the public internet.

## Source
[Azure Private Link Service overview](https://learn.microsoft.com/en-us/azure/private-link/private-link-service-overview)

## Category
networking

## Status
✅ implemented

## Architecture Overview
A Standard Load Balancer with an internal frontend is created in the provider VNet. A Private Link Service is attached to the LB frontend, exposing a service alias that consumers can create Private Endpoints against. `privateLinkServiceNetworkPolicies` is disabled on the provider subnet.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_virtual_network` | Provider VNet |
| `azurerm_subnet` | Provider subnet (PLS network policies disabled) |
| `azurerm_lb` | Standard Internal Load Balancer |
| `azurerm_private_link_service` | PLS with NAT IP configuration |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd networking/private-link-service/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add `auto_approval_subscription_ids` for automatic consumer approval
- Add `visibility_subscription_ids` to restrict who can discover the service
- Deploy a backend VM/VMSS and LB backend pool for a real service

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-loadbalancer 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-network-loadbalancer/azurerm/0.5.0). After initialization, run `python scripts/avm_terraform_plans.py networking/private-link-service/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan. The AVM supplies the Standard internal load balancer frontend used by the Private Link Service. The root Terraform configuration owns the service and its NAT configuration.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/private-link-service/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/load-balancer 0.8.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/load-balancer/0.8.0/avm/res/network/load-balancer). The load balancer module preserves the original frontend placement and backend pool identifiers. Probes and load-balancing rules explicitly request the standard service defaults where the original omitted them.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
