# Azure Migrate

Pattern #168 — Cloud migration assessment and planning using Azure Migrate.

## Overview

Azure Migrate provides a centralized hub to assess and migrate servers, databases, and web apps to Azure. This pattern deploys a Migrate Project with supporting Log Analytics workspace and storage.

## Architecture

- **Migrate Project** — Central hub for migration waves
- **Log Analytics Workspace** — Assessment and dependency data
- **Storage Account** — Discovered data and reports

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Migrate Project | `Microsoft.Migrate/MigrateProjects` | Migration hub |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | Assessment data |
| Storage Account | `Microsoft.Storage/storageAccounts` | Data storage |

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
  --resource-group rg-migrate-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Migrate overview](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview)
- [Migration journey](https://learn.microsoft.com/en-us/azure/migrate/concepts-migration-planning)
