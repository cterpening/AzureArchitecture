# Azure App Service Autoscale

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure App Service (PremiumV3 Linux) with Monitor Autoscale — scales out on CPU > 70% and scales in on CPU < 30%. System-assigned managed identity and HTTPS-only enforced.

## Source
[Autoscale in Azure](https://learn.microsoft.com/en-us/azure/azure-monitor/autoscale/autoscale-overview)

## Category
web

## Status
✅ implemented

## Architecture Overview
A PremiumV3 Linux App Service plan hosts a web app. Azure Monitor Autoscale monitors `CpuPercentage` on the plan and adjusts the instance count between 1 and 10 based on load. Scale-out triggers at 70% average CPU over 5 minutes; scale-in triggers at < 30%.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_service_plan` | PremiumV3 Linux plan |
| `azurerm_linux_web_app` | App Service with system identity |
| `azurerm_monitor_autoscale_setting` | CPU-based scale out/in rules |
| `azurerm_log_analytics_workspace` | Platform logs |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd web/app-service-autoscale/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add memory-based rules with `MemoryPercentage` metric
- Add scheduled profiles for known peak hours
- Replace CPU threshold with HTTP queue length for queue-driven scaling

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/app-service-autoscale/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $7.44 | $226.30 | $2,715.60 |
| Including example usage | $7.89 | $240.10 | $2,881.20 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
