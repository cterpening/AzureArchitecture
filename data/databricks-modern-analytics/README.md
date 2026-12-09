# Modern Analytics with Azure Databricks

The [taxi streaming and Delta ETL guide](../databricks-delta-lake/taxi-stream/README.md) covers the optional versioned job, two Event Hubs feeds, independent checkpoints, neighborhood serving tables, and the local Spark/Cosmos replay test.

**Pattern #263** | Category: `data` | CAF-compliant

## Overview

Modern analytics architecture using Azure Databricks as the unified lakehouse platform. Implements the Medallion (Bronze/Silver/Gold) architecture on ADLS Gen2, with Databricks Premium for Unity Catalog support and Azure Key Vault for secret management.

## Architecture

```
Source Systems
      ↓
 ADLS Gen2 / Bronze (raw ingestion)
      ↓
 Databricks Spark (cleanse + validate)
      ↓
 ADLS Gen2 / Silver (enriched Delta tables)
      ↓
 Databricks Spark (aggregate + feature eng.)
      ↓
 ADLS Gen2 / Gold (business-ready Delta tables)
      ↓
 Databricks SQL Warehouse / Power BI
```

## Source

[Modern analytics architecture with Azure Databricks](https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture)

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group | `rg-dbx-analytics-dev` | |
| ADLS Gen2 Storage | `stdbxdev` | HNS enabled, SystemAssigned MSI |
| Data Lake FS: bronze | `bronze` | Raw ingested data |
| Data Lake FS: silver | `silver` | Cleaned/enriched Delta tables |
| Data Lake FS: gold | `gold` | Business-ready aggregated tables |
| Databricks Workspace | `dbw-dbx-analytics-dev` | Premium SKU (required for Unity Catalog) |
| Key Vault | `kv-dbx-analytics-dev` | Secret backend for Databricks scopes |
| Log Analytics Workspace | `law-dbx-analytics-dev` | PerGB2018, 30-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Confidential)
- ✅ Managed identity: Storage Account (SystemAssigned)
- ✅ Diagnostic settings: Storage → Log Analytics (read/write), Key Vault → Log Analytics (audit)
- ✅ CAF naming convention: prefix-workload-environment

## Usage

```bash
terraform init
terraform plan -var="environment=prod" -var="owner=data-engineering"
terraform apply
```

## Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Azure region |
| `environment` | `dev` | Environment tag |
| `workload` | `dbx-analytics` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- Databricks Premium SKU required for Unity Catalog and advanced security features
- Managed resource group `mrg-dbx-analytics-dev` is created automatically by Databricks
- Databricks workspace MSI should be granted `Storage Blob Data Contributor` on the ADLS storage
- Unity Catalog metastore setup requires additional configuration via Databricks account console
