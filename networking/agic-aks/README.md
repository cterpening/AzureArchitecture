# Azure Application Gateway Ingress Controller (AGIC) on AKS

## Summary
AKS cluster with the AGIC add-on enabled, linking to a WAF_v2 Application Gateway. Kubernetes Ingress resources are automatically translated to App Gateway rules by the AGIC controller.

## Source
[What is Application Gateway Ingress Controller?](https://learn.microsoft.com/en-us/azure/application-gateway/ingress-controller-overview)

## Category
networking

## Status
✅ implemented

## Architecture Overview
An AKS cluster with Azure CNI networking uses the `ingress_application_gateway` add-on to configure a WAF_v2 Application Gateway as the cluster ingress. Kubernetes Ingress objects annotated with `kubernetes.io/ingress.class: azure/application-gateway` are automatically translated to App Gateway rules.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_kubernetes_cluster` | AKS with AGIC add-on and Azure CNI |
| `azurerm_application_gateway` | WAF_v2, OWASP 3.2, Detection mode |
| `azurerm_virtual_network` | Shared VNet for AKS and AGW subnets |
| `azurerm_public_ip` | Standard static PIP for AGW |
| `azurerm_log_analytics_workspace` | Platform logging |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd networking/agic-aks
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Enable HTTPS with certificate on frontend port 443
- Switch WAF mode to `Prevention` after rule tuning
- Add AKS node autoscaler for variable workloads

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-applicationgateway 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-network-applicationgateway/azurerm/0.6.0). After initialization, run `python scripts/avm_terraform_plans.py networking/agic-aks/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
