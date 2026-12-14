# Azure App Service Environment

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [enterprise workload](enterprise-workload/) connects a public WAF gateway to an internal web app, private API and private Cosmos DB container.

Pattern #212 — Azure App Service Environment v3 (ILB) in a dedicated VNet for high-isolation web hosting.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_app_service_environment_v3` | ASEv3 with ILB |
| `azurerm_service_plan` | Isolated v2 App Service Plan |
| `azurerm_virtual_network` | Dedicated VNet with ASE subnet |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-hostingenvironment 2.1.0](https://registry.terraform.io/modules/Azure/avm-res-web-hostingenvironment/azurerm/2.1.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/azure-app-service-environment/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/hosting-environment 0.5.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/hosting-environment/0.5.1/avm/res/web/hosting-environment). ASE uses the platform frontend scale factor of 15 and default upgrade preference, with the starter's original single-zone setting.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $9.26 | $281.78 | $3,381.36 |
| Including example usage | $9.72 | $295.58 | $3,546.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
