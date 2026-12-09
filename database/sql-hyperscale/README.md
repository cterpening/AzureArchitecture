# Azure SQL Hyperscale

Pattern #258 — Deploy an Azure SQL Database in the Hyperscale service tier (HS_Gen5_2) for unlimited storage scaling and rapid snapshot backups.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_mssql_server` | SQL Server v12 with MSI |
| `azurerm_mssql_database` | Hyperscale database (HS_Gen5_2) |

## Notes
- Hyperscale auto-scales storage up to 100 TiB without downtime
- Read replicas (0–4) add read scale-out capacity
- Backup is near-instant (log snapshots, not full copy)
- SKU `HS_Gen5_2` = Hyperscale Gen5, 2 vCores

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-sql-server 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-sql-server/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
