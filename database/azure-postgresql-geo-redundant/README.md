# Azure PostgreSQL Geo-Redundant

Pattern #207 — Azure Database for PostgreSQL Flexible Server with geo-redundant backup and zone-redundant HA.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_postgresql_flexible_server` | PostgreSQL 14 Flexible Server |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dbforpostgresql-flexibleserver 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-dbforpostgresql-flexibleserver/azurerm/0.3.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The secondary resource group adds a `-secondary` suffix. Each region needs its own resource group name.
