# Azure Data Factory ETL Pipeline

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

The optional [mainframe synchronization pipeline](mainframe-sync/) replicates a committed Db2 customer journal through a self-hosted integration runtime and reconciles inserts, updates and deletes with Azure SQL.

Implements the [Azure Data Factory ETL pattern](https://learn.microsoft.com/en-us/azure/data-factory/introduction) — a managed ETL/ELT service with ADLS Gen2 landing and curated zones, Azure SQL Database destination, Key Vault for credential management, and managed identity throughout. Covers the Copy Activity + data flow model for batch and incremental ingestion.

The optional regional replay profile deploys the finance audit pipeline to two factories. A durable SQL checkpoint controls which managed identity can publish and where the recovery factory resumes. [Deployment, cutover and local failure drill](replay/README.md)

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl>
- **Article Title**: Extract, transform, and load (ETL) on Azure

## Category

`data`

## Status

✅ implemented

## Architecture Overview

- **Azure Data Factory** — pipeline orchestration with system-assigned managed identity
- **ADLS Gen2 (raw)** — landing zone for raw ingested data (`landing` container)
- **ADLS Gen2 (curated)** — transformed/quality-controlled data (`curated` container)
- **Azure SQL Database** — relational destination for transformed datasets
- **Azure Key Vault** — credential store for linked service secrets
- **Log Analytics** — pipeline runs, activity runs, and trigger run diagnostics

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Data Factory | `adf-<project>-<env>-<suffix>` | System-assigned identity |
| Storage Account (raw) | `straw<project><suffix>` | ADLS Gen2 HNS enabled |
| Storage Account (curated) | `stcurated<project><suffix>` | ADLS Gen2 HNS enabled |
| SQL Server | `sql-<project>-<env>-<suffix>` | v12, Entra admin |
| SQL Database | `sqldb-<project>-<env>` | Standard S1 |
| Key Vault | `kv-<project>-<suffix>` | Standard, RBAC auth |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Azure CLI ≥ 2.50
- Terraform ≥ 1.0
- `Microsoft.DataFactory`, `Microsoft.Storage`, `Microsoft.Sql`, `Microsoft.KeyVault` providers registered

## Usage — Terraform

```bash
cd data/data-factory-etl/terraform
terraform init
terraform plan \
  -var="project_name=myetl" \
  -var="environment=dev" \
  -var="sql_admin_password=<secure-password>"
terraform apply \
  -var="project_name=myetl" \
  -var="environment=dev" \
  -var="sql_admin_password=<secure-password>"
```

## Usage — Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myetl-dev --location eastus
az deployment group create \
  --resource-group rg-myetl-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myetl environment=dev sqlAdminPassword='<secure-password>'
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `sql_sku` | `S1` | SQL Database SKU |
| `log_retention_days` | `30` | Log retention (days) |

## Security Considerations

- ADF uses **system-assigned managed identity** for all storage and Key Vault access
- RBAC assignments: `Storage Blob Data Contributor` on both storage accounts, `Key Vault Secrets User` on vault
- SQL Server AAD admin configured to current deployment principal
- Key Vault uses RBAC authorization mode (not access policies)
- TLS 1.2 enforced on storage and SQL

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.97 | $29.43 | $353.21 |
| Including example usage | $1.42 | $43.26 | $519.17 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- ADF: ~$1/1,000 activity runs + $0.25/DIU-hour for data flows
- ADLS Gen2: ~$0.02/GB/month
- SQL S1: ~$15/month
- Key Vault: ~$0.03/10,000 operations

## Known Gaps

- Self-hosted integration runtime not configured — add `azurerm_data_factory_integration_runtime_self_hosted` for on-premises sources
- Trigger definitions (schedule, tumbling window) not included — add `azurerm_data_factory_trigger_schedule`
- Pipeline definitions require ADF Studio or ARM template pipelines — this IaC provisions the infrastructure

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-datafactory-factory 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-datafactory-factory/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/data-factory-etl/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/data-factory/factory 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/data-factory/factory/0.14.0/avm/res/data-factory/factory).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
