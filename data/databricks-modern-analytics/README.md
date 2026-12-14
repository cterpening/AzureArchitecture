# Modern Analytics with Azure Databricks

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [SMB reporting scenario](smb-fabric/) publishes daily sales from two source systems and exposes the Delta table through a selective Fabric mirrored Unity Catalog. The check reconciles the consumer's channel totals after repeated ingestion.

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
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="environment=prod" -var="owner=data-engineering"
terraform -chdir=terraform apply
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

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-databricks-workspace 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-databricks-workspace/azurerm/0.6.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/databricks-modern-analytics/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/databricks/workspace 0.12.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/databricks/workspace/0.12.1/avm/res/databricks/workspace). For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Key Vault explicitly uses access policies. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.76 | $23.14 | $277.67 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
