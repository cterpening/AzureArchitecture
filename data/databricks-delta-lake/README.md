# Azure Databricks Delta Lake

The [taxi streaming and Delta ETL guide](taxi-stream/README.md) covers the optional versioned job, two Event Hubs feeds, independent checkpoints, neighborhood serving tables, and the local Spark/Cosmos replay test.

## Summary

Implements the [Azure Databricks Delta Lake](https://learn.microsoft.com/en-us/azure/databricks/delta/) analytics pattern — Azure Databricks Premium workspace with VNet injection, ADLS Gen2 Delta Lake storage organized in bronze/silver/gold medallion architecture, Key Vault for secrets, and diagnostic logs to Log Analytics.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/solution-ideas/articles/azure-databricks-modern-analytics-architecture>
- **Article Title**: Modern analytics architecture with Azure Databricks

## Category

`data`

## Status

✅ implemented

## Architecture Overview

- **Azure Databricks Premium** — workspace with VNet injection (custom public/private subnets with NSG delegation)
- **ADLS Gen2 (Delta Lake)** — HNS-enabled storage with bronze (raw), silver (cleansed), and gold (business-ready) containers
- **Key Vault** — secret scope backend for cluster configurations and credentials
- **VNet + NSG** — isolated network for Databricks clusters
- **Log Analytics** — cluster, DBFS, and account audit logs

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Databricks Workspace | `dbw-<project>-<env>-<suffix>` | Premium, VNet-injected |
| VNet | `vnet-<project>-<env>-<suffix>` | 10.10.0.0/16 |
| Public Subnet | `snet-dbw-public-<suffix>` | 10.10.1.0/24, delegated |
| Private Subnet | `snet-dbw-private-<suffix>` | 10.10.2.0/24, delegated |
| NSG | `nsg-<project>-<env>-<suffix>` | Shared across both subnets |
| Storage Account (Delta) | `stdelta<project><suffix>` | ADLS Gen2, HNS enabled |
| Key Vault | `kv-<project>-<suffix>` | Standard, purge-protected |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.Databricks`, `Microsoft.Storage`, `Microsoft.KeyVault`, `Microsoft.Network` providers registered
- Databricks provider registration: `az provider register --namespace Microsoft.Databricks`

## Usage — Terraform

```bash
cd data/databricks-delta-lake
terraform init
terraform plan -var="project_name=mydelta" -var="environment=dev"
terraform apply -var="project_name=mydelta" -var="environment=dev"
```

## Usage — Bicep

```bash
az group create --name rg-mydelta-dev --location eastus
az deployment group create \
  --resource-group rg-mydelta-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=mydelta environment=dev
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `databricks_sku` | `premium` | `standard` or `premium` |
| `log_retention_days` | `30` | Log retention (days) |

## Security Considerations

- Workspace is VNet-injected — clusters are not publicly addressable
- Key Vault uses RBAC. Terraform grants the workload identity Key Vault Secrets User and Storage Blob Data Contributor when you supply its object ID in `data_principal_id`.
- TLS 1.2 minimum enforced on storage

## Cost Considerations

- Databricks Premium: DBU cost depends on cluster size — separate from workspace cost
- ADLS Gen2: ~$0.02/GB/month storage + $0.004/10,000 operations
- Key Vault Standard: ~$0.03/10,000 operations

## Known Gaps

- Databricks clusters and jobs not configured via Terraform (requires Databricks provider)
- Azure Key Vault secret scope not auto-configured — must be done in Databricks workspace UI
- Unity Catalog not configured — extend with Databricks provider's `databricks_metastore`
