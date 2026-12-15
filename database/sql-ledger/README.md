# Azure SQL Ledger

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure SQL Database with Ledger enabled — providing cryptographic proof of data tamper-evidence. Database-level ledger captures all write operations in an append-only, verifiable history.

## Source
[Azure SQL Ledger overview](https://learn.microsoft.com/en-us/azure/azure-sql/database/ledger-overview)

## Category
database

## Status
✅ implemented

## Architecture Overview
An Azure SQL Database (General Purpose, Gen5, 2 vCores) has `ledger_enabled = true` at the database level. All ledger table write history is stored in a verifiable digest backed by GRS storage. The SQL Server uses system-assigned managed identity.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_mssql_server` | SQL Server with system identity |
| `azurerm_mssql_database` | GP_Gen5_2 database with ledger enabled |
| `azurerm_storage_account` (GRS) | Ledger digest storage |
| `azurerm_log_analytics_workspace` | 90-day audit log retention |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Change `sql_admin_password` to a strong value before deployment

## Usage
```bash
cd database/sql-ledger/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Enable Azure AD authentication and disable SQL auth for production
- Configure Azure Confidential Ledger for cross-organisation verification
- Add Transparent Data Encryption (TDE) with customer-managed keys

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/sql-ledger/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/sql/server 0.23.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/sql/server/0.23.2/avm/res/sql/server). The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $7.46 | $227.02 | $2,724.25 |
| Including example usage | $7.93 | $241.29 | $2,895.47 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
