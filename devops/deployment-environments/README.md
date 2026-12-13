# Azure Deployment Environments

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #165 — Self-service cloud environments for development teams using Azure Deployment Environments.

## Overview

Azure Deployment Environments enables development teams to quickly create app infrastructure with project-based templates while maintaining governance and security controls. This pattern deploys a Dev Center with a Project.

## Architecture

- **Dev Center** — Central hub with system-assigned managed identity
- **Dev Center Project** — Team-scoped project with developer quotas
- **Environment Types** — Defined per project (dev/test/prod) — added post-deploy
- **Catalog** — ARM/Bicep templates stored in Azure Repos or GitHub

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Dev Center | `Microsoft.DevCenter/devcenters` | Central hub |
| Dev Center Project | `Microsoft.DevCenter/projects` | Team project |

## Usage

### Terraform
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init
terraform -chdir=terraform plan
terraform -chdir=terraform apply
```

### Bicep
```bash
az deployment group create \
  --resource-group rg-depenv-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Deployment Environments overview](https://learn.microsoft.com/en-us/azure/deployment-environments/overview-what-is-azure-deployment-environments)
- [Dev Center concepts](https://learn.microsoft.com/en-us/azure/deployment-environments/concept-environments-key-concepts)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-devcenter-devcenter 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-devcenter-devcenter/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/deployment-environments/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/dev-center/devcenter 0.2.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/dev-center/devcenter/0.2.1/avm/res/dev-center/devcenter).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
