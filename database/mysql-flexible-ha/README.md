# Azure Database for MySQL HA

Pattern #257 — Deploy MySQL Flexible Server with Zone-Redundant HA, geo-redundant backup, and GeneralPurpose tier.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_mysql_flexible_server` | MySQL 8.0.21, ZoneRedundant HA (zone 1 + standby zone 2) |

## Notes
- `ZoneRedundant` HA: primary in Zone 1, synchronous standby in Zone 2
- Geo-redundant backup: enables cross-region restore capability
- Failover is automatic (~60-120 seconds RTO)

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-dbformysql-flexibleserver 0.1.9](https://registry.terraform.io/modules/Azure/avm-res-dbformysql-flexibleserver/azurerm/0.1.9). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
