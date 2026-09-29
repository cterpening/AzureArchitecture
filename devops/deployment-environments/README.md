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
