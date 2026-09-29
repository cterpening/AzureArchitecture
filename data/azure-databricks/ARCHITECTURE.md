# Architecture — Azure Databricks

## Pattern
Collaborative Spark analytics with notebooks, jobs, and Unity Catalog governance.

## Key Design Decisions

1. **Premium SKU** — RBAC, cluster policies, table ACLs
2. **Unity Catalog** — centralized data governance across workspaces
3. **Managed resource group** — Databricks-managed VMs and storage
4. **Auto-termination** — clusters shut down after idle period
