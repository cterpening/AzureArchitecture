# Azure Application Gateway Ingress Controller (AGIC) on AKS

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [multitenant Application Gateway for Containers deployment](multitenant-gateway/) uses Gateway API with separate tenant HTTPS listeners and route permissions.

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
cd networking/agic-aks/terraform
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

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/agic-aks/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/container-service/managed-cluster 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/container-service/managed-cluster/0.15.0/avm/res/container-service/managed-cluster). The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.37 | $406.61 | $4,879.32 |
| Including example usage | $13.82 | $420.41 | $5,044.92 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
