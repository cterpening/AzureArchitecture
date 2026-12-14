# Azure Static Web Apps (Hybrid Rendering)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Static Web Apps (Standard SKU) configured for hybrid rendering — combining static pre-rendered content with server-side rendered (SSR) API routes. Supports staging environments and custom domains.

## Source
[Azure Static Web Apps overview](https://learn.microsoft.com/en-us/azure/static-web-apps/overview)

## Category
web

## Status
✅ implemented

## Architecture Overview
A Static Web Apps instance in the Standard SKU is deployed. Standard tier enables hybrid rendering with SSR functions, linking to Azure Functions (either managed or bring-your-own), custom domain support, and private endpoints.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_static_web_app` | Standard-tier SWA for hybrid rendering |
| `azurerm_log_analytics_workspace` | Workspace for platform logs |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Standard SKU required for SSR / hybrid features

## Usage
```bash
cd web/static-web-apps-hybrid/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Integrate with GitHub Actions via the API key output for CI/CD deployment
- Add `azurerm_static_web_app_custom_domain` for custom domain binding
- Enable private endpoints for internal traffic only

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-staticsite 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-web-staticsite/azurerm/0.7.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/static-web-apps-hybrid/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/static-site 0.9.6](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/static-site/0.9.6/avm/res/web/static-site).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.30 | $9.00 | $108.00 |
| Including example usage | $0.75 | $22.80 | $273.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
