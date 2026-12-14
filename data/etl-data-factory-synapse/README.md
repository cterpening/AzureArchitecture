# ETL/ELT with Azure Data Factory + Synapse Analytics

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

**Pattern #262** | Category: `data` | CAF-compliant

The [Bicep template](bicep/main.bicep) requires the secure parameter `sqlAdministratorLoginPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Overview

Modern ETL/ELT pipeline using Azure Data Factory for orchestration and Azure Synapse Analytics for large-scale transformation. ADLS Gen2 serves as the landing/curated zone, with raw and curated filesystem containers implementing a medallion-style data lake pattern.

## Architecture

```
Source Systems → ADF Pipelines (Extract)
                      ↓
              ADLS Gen2 / raw zone
                      ↓
        Synapse Spark Pool (Transform / ELT)
                      ↓
           ADLS Gen2 / curated zone
                      ↓
        Synapse SQL Pool / Power BI (Load / Serve)
```

## Source

[ETL vs ELT — Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/data-guide/relational-data/etl)

## Finance landing-zone baseline

The Terraform and Bicep starters, including their Azure Verified Modules variants, support an independent finance landing-zone pipeline. It uses a self-hosted integration runtime to extract SQL Server batches, Databricks to maintain bronze, silver and gold Delta layers, and Azure SQL to publish a daily account snapshot. [Finance deployment, permissions and workload test](finance-baseline/README.md)

## Optional sales warehouse

All four implementations can add a batch pipeline to the starter's Data Factory. It loads a customer dimension and sales fact table in an Azure SQL database you supply. The report groups sales by customer and uses integer cents. Upstream extraction, Fabric capacity, OneLake and Power BI reports are separate parts of the reference architecture. [Small and medium business data warehouses](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/small-medium-data-warehouse)

1. Use an Azure SQL database with a Microsoft Entra administrator. Select an integration runtime in this factory that can reach the database and validate its server certificate. Both implementations accept an existing runtime name and otherwise use `AutoResolveIntegrationRuntime`. Configure the private network path if your database requires private access. [Azure SQL connector](https://learn.microsoft.com/en-us/azure/data-factory/connector-azure-sql-database)
2. Set Terraform's `sales_warehouse = { server = "example.database.windows.net", database = "sales", integration_runtime = "PrivateSqlRuntime" }`, or set the equivalent Bicep parameter `salesWarehouse` with keys `server`, `database`, `integrationRuntime`. Omit the parameter to retain the original deployment.
3. In a database with unused `Wh*` object names, run the schema once using a SQL client that recognizes `GO`. As the Entra administrator, replace the bracketed factory name below with the factory's managed identity name. The pipeline uses its system-assigned identity. [Warehouse schema](warehouse/schema.sql)

```sql
CREATE USER [your-data-factory-name] FROM EXTERNAL PROVIDER;
GRANT EXECUTE ON dbo.LoadWarehouseBatch TO [your-data-factory-name];
GRANT SELECT ON dbo.WhSalesByCustomer TO [your-data-factory-name];
```

4. Have the source publisher insert a complete delta and its row count in one transaction. Batch IDs start at 1 and increase by one. Keep published batches immutable. A later batch can correct the amount or customer for an existing sale, and updates to a customer's name change its current reporting label.

```sql
BEGIN TRANSACTION;
INSERT INTO dbo.WhSaleStage (BatchId, SaleId, CustomerId, CustomerName, AmountCents)
VALUES (1, 10, 7, N'North', 250), (1, 10, 7, N'North', 250), (1, 11, 7, N'North', 300);
INSERT INTO dbo.WhBatch (BatchId, ExpectedRows) VALUES (1, 3);
COMMIT TRANSACTION;
```

5. In Data Factory, run `LoadSalesWarehouse` with the string parameter `batchId` set to `"1"`. The reporting activity returns two sales and 550 cents for the sample. Replaying the batch preserves those totals. Conflicting rows or a missing preceding batch fail the load. The checkpoint and both target tables commit together. [Pipeline activities](warehouse/activities.json)

Run these checks from this starter's root using Terraform 1.7+, Bicep CLI with snapshot support, Python and Docker. The SQL fixture creates an isolated local Babelfish container and removes it after the tests.

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py
python -m pip install python-tds==1.17.1
python warehouse/tests/test_load.py
```

The two Terraform variants each passed four mock plans. Each Bicep variant passed default and configured snapshots (`--avm` selects the module variant), and AVM baseline parity checks passed. Four TDS integration tests cover corrections, duplicate source rows, concurrent replay, incomplete batches, conflicting records and display names, checkpoint rollback and grouped report totals. Confirm managed identity access, integration runtime networking and actual ADF execution in the target environment.

## Resources Deployed

| Resource | Name Pattern | Notes |
|----------|-------------|-------|
| Resource Group | `rg-etl-adf-syn-dev` | |
| ADLS Gen2 Storage | `stadldev` | HNS enabled, SystemAssigned MSI |
| Data Lake FS: raw | `raw` | Landing zone for ingested data |
| Data Lake FS: curated | `curated` | Transformed/enriched data |
| Azure Data Factory | `adf-etl-adf-syn-dev` | SystemAssigned MSI |
| Synapse Workspace | `syn-etl-adf-syn-dev` | SystemAssigned MSI |
| Synapse Spark Pool | `sparkpool` | MemoryOptimized Small, auto-scale 3–5 |
| Log Analytics Workspace | `law-etl-adf-syn-dev` | PerGB2018, 30-day retention |

## CAF Compliance

- ✅ All 6 mandatory tags (Environment, Workload, ManagedBy, Owner, CostCenter, DataClassification=Confidential)
- ✅ Managed identity: Data Factory (SystemAssigned), Synapse Workspace (SystemAssigned), Storage (SystemAssigned)
- ✅ Diagnostic settings: ADF → Log Analytics (ActivityRuns, PipelineRuns, TriggerRuns), Synapse → Log Analytics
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
| `workload` | `etl-adf-syn` | Workload name |
| `owner` | `platform-team` | Owner tag |
| `cost_center` | `CC-001` | Cost center tag |

## Notes

- Synapse SQL administrator password is a <supply securely at runtime>; use Key Vault reference or Terraform variable with sensitive = true in production
- Synapse Spark Pool uses auto-pause after 15 minutes to minimize cost in dev/test
- ADF SystemAssigned MSI should be granted `Storage Blob Data Contributor` on the storage account

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Spark runtime upgrade

Terraform uses AzureRM 4.58 and explicitly selects Synapse Spark 3.5. Set `ARM_SUBSCRIPTION_ID` to the intended subscription when authenticating with Azure CLI. Run `terraform -chdir=terraform init -upgrade` and review the state-backed plan. Test notebooks, libraries, serialized data and scheduled jobs on a separate 3.5 pool before moving an existing workload. Keep the former deployment until the cutover is verified. [Microsoft Synapse runtime support](https://learn.microsoft.com/en-us/azure/synapse-analytics/spark/apache-spark-version-support)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-datafactory-factory 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-datafactory-factory/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/etl-data-factory-synapse/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/data-factory/factory 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/data-factory/factory/0.14.0/avm/res/data-factory/factory).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.82 | $24.98 | $299.81 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
