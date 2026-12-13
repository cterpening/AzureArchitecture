# Azure Migrate

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #168 — Cloud migration assessment and planning using Azure Migrate.

The [Skytap Power migration pilot](skytap-power/) stages permitted LPAR backups in a private Azure container and verifies the restored workload on its target partition.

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

## Exadata Database@Azure migration

The optional Terraform `exadata_target` input and Bicep `exadataTarget` parameter create a database VM cluster on existing entitled infrastructure. Fill in the [cluster profile](oracle/exadata.example.json) with the regional infrastructure ID, delegated client subnet, DB server IDs, approved Grid Infrastructure version, public SSH keys, capacity and selected license model. Provision the target Oracle database through the supported Oracle service before evaluating the migration. [Cluster API requirements](https://learn.microsoft.com/en-us/rest/api/oracle/cloud-vm-clusters/create-or-update?view=rest-oracle-2024-06-01)

The [evaluation helper](oracle/check_evaluation.py) supports the ZDM 26.1 logical offline workflow. On the ZDM host, use `evaluate --help` with the top-level response-file argument to construct the evaluation. Record the returned job ID and response-file digest. Use `check` with both values to validate the job type, response file, status and required Data Pump phases. The owner runs the actual ZDM evaluation on the restored source and entitled target. [Oracle logical migration procedure](https://docs.oracle.com/en/database/oracle/zero-downtime-migration/zdmpl/)

The [local Data Pump test](oracle/test_datapump.py) exports receipt tables, restores them into a fresh schema and verifies columns, keys, line counts, values and a new transaction after reconnect. Run it only against a disposable loopback Oracle Free PDB, using `ORACLE_PROOF_DSN` and its local `ORACLE_PROOF_SYSTEM_PASSWORD`. The test creates disposable schemas and a dump file. Record the application interruption separately during an actual Exadata rehearsal.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
