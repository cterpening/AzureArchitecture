# Azure Synapse Analytics End-to-End

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

All four variants can add Event Hubs Capture and storage access for a Synapse Spark job that maintains an inventory Delta table from PostgreSQL changes. The example includes a serverless SQL query and a local Spark replay test. [Near real-time lakehouse workflow](lakehouse-cdc/README.md)

> **Source**: [Azure Architecture Center — Azure Synapse Analytics end-to-end](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end)
> **Category**: Data
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Fabric Migration Notice

> ℹ️ **New analytics projects should consider Microsoft Fabric.** Azure Synapse Analytics remains fully supported and GA, but Microsoft recommends **Microsoft Fabric** as the strategic platform for new analytics workloads. Fabric unifies Synapse Spark, Data Warehouse, Data Factory, Power BI, and Real-Time Intelligence into a single SaaS experience.
>
> - **Existing Synapse workloads**: continue running — no forced migration
> - **New projects**: evaluate [Microsoft Fabric](https://learn.microsoft.com/en-us/fabric/get-started/microsoft-fabric-overview) first
> - **Migration guide**: [Migrate from Azure Synapse Analytics to Microsoft Fabric](https://learn.microsoft.com/en-us/fabric/data-warehouse/migration-synapse-dedicated-sql-pool-warehouse)
>
> See also: the [`data/microsoft-fabric-analytics/`](../microsoft-fabric-analytics/) pattern in this repo.

## Overview

This pattern deploys an **end-to-end Azure Synapse Analytics** platform — ADLS Gen2 data lake with raw/curated/synapse containers, a Synapse workspace with managed VNet, a Spark pool for big data processing, and optional dedicated SQL pool for enterprise data warehousing.

## Architecture

```
Data Sources (ingestion)
        │
        ▼
┌─────────────────────────────────────────────────────────────────────┐
│ ADLS Gen2 Storage Account (HNS enabled)                             │
│  raw/     → Landing zone for raw data                               │
│  curated/ → Processed, business-ready data                          │
│  synapse/ → Synapse workspace artifacts                              │
└─────────────────────┬───────────────────────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────────────────────┐
│ Azure Synapse Analytics Workspace                                   │
│  (Managed VNet enabled)                                             │
│                                                                     │
│  ┌──────────────────────┐  ┌──────────────────────────────────────┐│
│  │  Synapse Spark Pool   │  │  Serverless SQL Pool (built-in)      ││
│  │  MemoryOptimized/    │  │  Query data lake with T-SQL          ││
│  │  Small, 3-10 nodes   │  │  Pay-per-query                       ││
│  │  Auto-pause: 15 min  │  │                                      ││
│  └──────────────────────┘  └──────────────────────────────────────┘│
│                                                                     │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │  Dedicated SQL Pool (optional — high cost)                   │  │
│  │  DW100c-DW30000c, MPP engine for complex analytics           │  │
│  └──────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
│
┌─────────────────┐  ┌──────────────┐  ┌────────────────────────────┐
│  Key Vault      │  │  Log Analytics│  │  User Identity             │
│  Secrets/certs  │  │  Synapse logs │  │  Storage Blob Contributor  │
└─────────────────┘  └──────────────┘  └────────────────────────────┘
```

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| Synapse Workspace | `azurerm_synapse_workspace` | Central analytics platform |
| ADLS Gen2 | `azurerm_storage_account` (HNS) | Data lake storage |
| Spark Pool | `azurerm_synapse_spark_pool` | Big data / ML processing |
| Dedicated SQL Pool | `azurerm_synapse_sql_pool` (optional) | DWH analytics |
| Key Vault | `azurerm_key_vault` | Credentials management |
| Log Analytics | `azurerm_log_analytics_workspace` | Diagnostic logs |
| User Identity | `azurerm_user_assigned_identity` | Secretless auth |

## CAF Compliance

- **Naming**: `syn-`, `st` (ADLS), `kv-`, `log-`, `id-`
- **Tagging**: 6 mandatory CAF tags including `DataClassification=Confidential`
- **Network**: Managed VNet enabled for Synapse workspace
- **Storage**: HNS (ADLS Gen2), TLS 1.2, no public blob access
- **Monitoring**: SynapseRbacOperations, GatewayApiRequests, BuiltinSqlReqsEnded logs

## Deployment

```bash
cd data/synapse-analytics-end-to-end

cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform apply tfplan
```

## References

- [Azure Synapse Analytics end-to-end](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end)
- [Synapse Analytics documentation](https://learn.microsoft.com/en-us/azure/synapse-analytics/)
- [ADLS Gen2 best practices](https://learn.microsoft.com/en-us/azure/storage/blobs/data-lake-storage-best-practices)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform credentials

Inject `TF_VAR_synapse_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform monitoring upgrade

Terraform consolidates workspace logs into one Synapse diagnostic setting. An upgrade can remove the former duplicate setting. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Spark runtime upgrade

Terraform uses AzureRM 4.58 and explicitly selects Synapse Spark 3.5. Set `ARM_SUBSCRIPTION_ID` to the intended subscription when authenticating with Azure CLI. Run `terraform -chdir=terraform init -upgrade` and review the state-backed plan. Test notebooks, libraries, serialized data and scheduled jobs on a separate 3.5 pool before moving an existing workload. Keep the former deployment until the cutover is verified. [Microsoft Synapse runtime support](https://learn.microsoft.com/en-us/azure/synapse-analytics/spark/apache-spark-version-support)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-synapse-workspace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-synapse-workspace/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/synapse-analytics-end-to-end/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/synapse/workspace 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/synapse/workspace/0.16.0/avm/res/synapse/workspace). The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Key Vault explicitly uses Azure RBAC for data access. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Logs or secrets only · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.38 | $11.53 | $138.36 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
