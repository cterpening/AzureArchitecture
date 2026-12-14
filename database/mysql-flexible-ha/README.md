# Azure Database for MySQL HA

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/mysql-flexible-ha/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/db-for-my-sql/flexible-server 0.5.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/db-for-my-sql/flexible-server/0.5.0/avm/res/db-for-my-sql/flexible-server). MySQL uses 32 GiB, the 360-IOPS baseline and storage autogrowth. AVM 0.5.0 leaves the existing Defender configuration under operator control. This release leaves Defender for Databases under the operator's control. Subsequent releases always write its configuration.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.21 | $249.66 | $2,995.92 |
| Including example usage | $8.66 | $263.46 | $3,161.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
