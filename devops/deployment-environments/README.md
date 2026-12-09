# Azure Deployment Environments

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
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan
terraform apply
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
