# Architecture Notes — Modern Analytics with Azure Databricks

## Design Decisions

### Databricks Lakehouse vs Traditional Data Warehouse
The Databricks Lakehouse pattern unifies data lake storage (ADLS Gen2) with data warehouse query performance (Delta Lake ACID transactions + vectorized queries). This eliminates data duplication between lakes and warehouses while providing BI-grade query performance.

### Medallion Architecture (Bronze / Silver / Gold)
| Layer | Zone | Processing | Format |
|-------|------|-----------|--------|
| Bronze | `bronze` | Raw ingest, schema validation | JSON/Parquet/CSV |
| Silver | `silver` | Dedup, clean, enrich, join | Delta Lake |
| Gold | `gold` | Aggregate, business metrics | Delta Lake |

Bronze is append-only; Silver/Gold support MERGE/UPSERT via Delta Lake.

### Databricks Premium SKU
Premium is required for:
- Unity Catalog (enterprise data governance)
- Databricks SQL Warehouses
- Row/column-level security
- Cluster policies and access control

### Key Vault Secret Backend
Databricks secret scopes back-end by Key Vault — cluster configs and notebook code reference `dbutils.secrets.get(scope, key)` instead of embedding credentials. This keeps secrets out of notebooks and job configs.

## Security Considerations

- ADLS Gen2 SystemAssigned MSI: grant `Storage Blob Data Contributor` to Databricks workspace SP
- Key Vault RBAC authorization enabled (`enableRbacAuthorization: true`)
- Databricks IP access list (not deployed in sandbox) should restrict workspace access in production
- Enable Databricks Workspace Encryption with customer-managed keys in production

## Scalability

| Dimension | Dev | Production |
|-----------|-----|-----------|
| Cluster Policy | Interactive (all-purpose) | Job clusters only |
| Spot Instances | Optional | Enabled for cost optimization |
| Storage Replication | LRS | GRS |
| Delta Cache | Standard | NVMe SSDs |
| Unity Catalog | Single region | Multi-region federation |

## Known Gaps (sandbox vs production)

1. No Unity Catalog metastore — requires account-level admin setup via Databricks account console
2. No cluster autoscaling policies — production should define cluster policies in Terraform using `databricks` provider
3. No Private Endpoints — production should use VNet injection + private link for workspace
4. No Databricks Workflows (formerly Jobs) — pipeline orchestration managed separately
5. No Azure Monitor integration — configure Databricks cluster log delivery to Log Analytics

## References

- [Modern analytics architecture with Azure Databricks](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture)
- [Delta Lake documentation](https://docs.delta.io/latest/index.html)
- [Unity Catalog overview](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/)
- [Databricks on Azure](https://learn.microsoft.com/en-us/azure/databricks/)
