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
