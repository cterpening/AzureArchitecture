# Azure SQL Managed Instance Auto-failover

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
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-sql-managedinstance 0.3.3](https://registry.terraform.io/modules/Azure/avm-res-sql-managedinstance/azurerm/0.3.3). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
