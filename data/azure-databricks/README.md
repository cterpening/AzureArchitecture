# Azure Databricks

Pattern #185 — Apache Spark-based analytics with Azure Databricks Premium workspace.

## Overview

Azure Databricks is an Apache Spark-based analytics platform optimized for Azure. Premium SKU includes RBAC, cluster policies, and Unity Catalog support.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Databricks Workspace | `Microsoft.Databricks/workspaces` | Spark analytics |

## References

- [Azure Databricks overview](https://learn.microsoft.com/en-us/azure/databricks/introduction/)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-databricks-workspace 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-databricks-workspace/azurerm/0.6.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
