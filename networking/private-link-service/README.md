# Azure Private Link Service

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
cd networking/private-link-service
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add `auto_approval_subscription_ids` for automatic consumer approval
- Add `visibility_subscription_ids` to restrict who can discover the service
- Deploy a backend VM/VMSS and LB backend pool for a real service
