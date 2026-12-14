# Azure SQL Managed Instance Auto-failover

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #205 — Azure SQL Managed Instance with General Purpose SKU, VNet isolation, and system-assigned identity.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_mssql_managed_instance` | SQL MI (GP_Gen5, 4 vCores) |
| `azurerm_virtual_network` | VNet with MI delegation |
| `azurerm_network_security_group` | NSG for MI subnet |
| `azurerm_route_table` | Route table for MI |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-sql-managedinstance 0.3.3](https://registry.terraform.io/modules/Azure/avm-res-sql-managedinstance/azurerm/0.3.3). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py database/azure-sql-managed-instance-auto/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/sql/managed-instance 0.5.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/sql/managed-instance/0.5.1/avm/res/sql/managed-instance). The instance uses the service-default connection policy, UTC, TLS 1.2 and geo-redundant backup storage where the original leaves them implicit. The module sends an Entra administrator type without adding an administrator identity.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.61 | $444.48 | $5,333.72 |
| Including example usage | $15.07 | $458.28 | $5,499.32 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
