# Azure Migrate

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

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
terraform -chdir=terraform init
terraform -chdir=terraform plan
terraform -chdir=terraform apply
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

Both entry points bind the project to its utility storage account and apply CAF tags at the project scope through the Azure tag resource. That resource owns the complete project tag set. Supply existing operator-managed tags in `additional_project_tags` or `additionalProjectTags` before applying to an adopted project. Use an Azure Migrate appliance on an approved network to verify discovery and storage access. [Migrate project schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.migrate/2023-01-01/migrateprojects) · [Azure tag support](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/tag-support#microsoftmigrate)

Set `enable_utility_blob_logs` (Terraform) or `enableUtilityBlobLogs` (Bicep) to collect read, write and delete operations on the utility Blob service. The Terraform option also requires `enable_monitoring`. Log ingestion is opt-in and can incur charges. The project itself has no documented resource-log categories. [Azure Blob resource logs](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-storage-storageaccounts-blobservices-logs)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.Migrate/migrateProjects.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Migrate/migrateProjects.

## Private Oracle migration target

Terraform input `oracle_target` and Bicep parameter `oracleTarget` add a private standby VM with two data disks and a route through an existing hub appliance. Supply the approved gallery image version, public SSH key, subnet ranges and hub routing details in the [target profile](oracle/target.example.json). The two directions of hub peering are included. The database owner sizes the disks, configures the hybrid route, restores the source and prepares the physical standby.

Install the [Oracle driver requirements](oracle/requirements.txt) and run `python oracle/rehearse.py --help` for the observation and receipt commands. Supply the application or monitoring connection through `ORACLE_PROOF_DSN`, `ORACLE_PROOF_USER` and `ORACLE_PROOF_PASSWORD`. Set up the [receipt tables](oracle/schema.sql) in a dedicated test schema. Use `observe` twice and `check` to compare lag readings, then `put` and `read` to reconcile one synthetic transaction across an operator-controlled switchover. [Migration rehearsal](../../catalog/oracle-migration-rehearsal.md)
