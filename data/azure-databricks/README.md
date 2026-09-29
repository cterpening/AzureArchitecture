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
