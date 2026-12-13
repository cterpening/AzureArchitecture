# Azure Databricks Delta Lake

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [taxi streaming and Delta ETL guide](taxi-stream/README.md) covers the optional versioned job, two Event Hubs feeds, independent checkpoints, neighborhood serving tables, and the local Spark/Cosmos replay test.

The [shipment model workflow](mlops/README.md) uses a versioned Delta dataset, logs training in MLflow, evaluates a candidate against the registered champion and scores a bounded batch with the selected version.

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
cd data/databricks-delta-lake/terraform
terraform init
terraform plan -var="project_name=mydelta" -var="environment=dev"
terraform apply -var="project_name=mydelta" -var="environment=dev"
```

## Usage — Bicep

Run this example from the starter folder containing this README.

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

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.75 | $22.96 | $275.46 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Databricks Premium: DBU cost depends on cluster size — separate from workspace cost
- ADLS Gen2: ~$0.02/GB/month storage + $0.004/10,000 operations
- Key Vault Standard: ~$0.03/10,000 operations

## Known Gaps

- Databricks clusters and jobs not configured via Terraform (requires Databricks provider)
- Azure Key Vault secret scope not auto-configured — must be done in Databricks workspace UI
- Unity Catalog not configured — extend with Databricks provider's `databricks_metastore`

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-databricks-workspace 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-databricks-workspace/azurerm/0.6.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/databricks-delta-lake/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/databricks/workspace 0.12.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/databricks/workspace/0.12.1/avm/res/databricks/workspace). For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Key Vault explicitly uses Azure RBAC for data access. Check the parent storage account ARM ID for each container in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
