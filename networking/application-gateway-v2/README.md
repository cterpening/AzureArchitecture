# Azure Application Gateway v2

Pattern #179 — WAF-enabled Application Gateway v2 for secure web application delivery.

## Overview

Azure Application Gateway v2 provides layer-7 load balancing with integrated WAF (OWASP 3.2) and autoscaling. This pattern deploys a WAF_v2 gateway with public IP, backend pool, and prevention-mode WAF.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| VNet | `Microsoft.Network/virtualNetworks` | Gateway network |
| Public IP | `Microsoft.Network/publicIPAddresses` | Public endpoint |
| App Gateway | `Microsoft.Network/applicationGateways` | WAF + L7 LB |

## References

- [Application Gateway overview](https://learn.microsoft.com/en-us/azure/application-gateway/overview)
- [WAF policy](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-applicationgateway 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-network-applicationgateway/azurerm/0.6.0). After initialization, run `python scripts/avm_terraform_plans.py networking/application-gateway-v2/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
