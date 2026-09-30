# Architecture Notes — ETL/ELT with Azure Data Factory + Synapse Analytics

## Design Decisions

### ETL vs ELT
This pattern implements the modern **ELT** approach: data is loaded into the data lake first (raw zone), then transformed in-place using Synapse Spark. This allows:
- Retaining raw data for reprocessing
- Schema-on-read flexibility
- Parallel transformation workloads at scale

### Medallion Architecture
The ADLS Gen2 storage uses two zones:
| Zone | Filesystem | Contents |
|------|-----------|---------|
| Raw | `raw` | Unmodified source data (JSON, CSV, Parquet) |
| Curated | `curated` | Cleaned, enriched, Delta format data |

A gold/serving layer would typically be implemented in Synapse Dedicated SQL Pool or Azure SQL for BI consumption.

### ADF for Orchestration
Azure Data Factory handles:
- Scheduling and triggering pipelines
- Copy activities from source systems (SQL, Blob, SaaS)
- Monitoring and alerting on pipeline failures
- Integration runtime management for on-premises connectivity

### Synapse Spark for Transformation
Synapse Spark pools provide:
- Distributed DataFrame processing (PySpark/Scala)
- Delta Lake support for ACID transactions
- Auto-scale (3–5 nodes) to match workload demand
- Auto-pause to eliminate idle cost

## Security Considerations

- ADF SystemAssigned MSI → RBAC on storage (no connection string secrets)
- Synapse SystemAssigned MSI → RBAC on storage for SQL On-Demand access
- SQL admin password in Terraform variable — use `sensitive = true` and inject via Key Vault in CI/CD
- Enable Synapse Managed VNet and Private Endpoints in production

## Scalability

| Dimension | Dev | Production |
|-----------|-----|-----------|
| Spark Pool Size | Small (4 vCores) | Large (16 vCores) |
| Node Count | 3–5 | 5–25 |
| Storage Replication | LRS | GRS |
| Dedicated SQL Pool | Not deployed | DW100c–DW1000c |

## Known Gaps (sandbox vs production)

1. No dedicated SQL pool — sandbox uses serverless SQL; production should add `azurerm_synapse_sql_pool`
2. No ADF linked services or pipelines in IaC — pipeline definitions managed via ADF Git integration
3. No Private Endpoints — production should enable Synapse Managed VNet
4. No Azure Purview integration — production should connect Purview for data catalog and lineage

## References

- [ETL vs ELT guide](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl)
- [Azure Data Factory documentation](https://learn.microsoft.com/en-us/azure/data-factory/)
- [Azure Synapse Analytics documentation](https://learn.microsoft.com/en-us/azure/synapse-analytics/)
- [Medallion architecture](https://learn.microsoft.com/en-us/azure/databricks/lakehouse/medallion)
