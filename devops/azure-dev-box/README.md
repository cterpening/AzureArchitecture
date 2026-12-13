# Azure Dev Box

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Microsoft Dev Box retires September 18, 2028. This starter creates Dev Center and project scaffolding. Check subscription eligibility before provisioning a Dev Box pool and use Microsoft's Windows 365 migration guidance for existing developer workstations. [Microsoft retirement guide](https://learn.microsoft.com/en-us/azure/dev-box/dev-box-windows-365-announcement)

## Summary
Azure Dev Center with a Dev Box project. Dev Box provides cloud-hosted developer workstations that can be spun up from standardised image pools.

## Source
[Azure Dev Box overview](https://learn.microsoft.com/en-us/azure/dev-box/overview-what-is-microsoft-dev-box)

## Category
devops

## Status
✅ implemented

## Architecture Overview
A Dev Center is the management hub for Dev Box. Projects map to development teams and can limit the number of Dev Boxes per developer. Dev Box definitions (image + compute) and pools are added post-deployment.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_dev_center` | Dev Center with system identity |
| `azurerm_dev_center_project` | Project for a development team |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Microsoft Intune-joined developer workstations require appropriate AAD configuration

## Usage
```bash
cd devops/azure-dev-box/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add Dev Box definitions via Azure portal or ARM after infrastructure is in place
- Add network connections to attach Dev Boxes to corporate VNets
- Configure RBAC: `DevCenter Dev Box User` role for developers

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-devcenter-devcenter 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-devcenter-devcenter/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/azure-dev-box/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/dev-center/devcenter 0.2.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/dev-center/devcenter/0.2.1/avm/res/dev-center/devcenter).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
