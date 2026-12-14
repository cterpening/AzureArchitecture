# Azure Synapse Analytics

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #184 — Unified analytics platform combining big data and data warehousing.

The [Bicep template](bicep/main.bicep) requires the secure parameter `sqlAdministratorLoginPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Overview

Azure Synapse Analytics integrates data warehousing, big data exploration, and data integration. This pattern deploys a Synapse workspace with ADLS Gen2 storage.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ADLS Gen2 | `Microsoft.Storage/storageAccounts` | Data lake storage |
| Synapse Workspace | `Microsoft.Synapse/workspaces` | Analytics hub |

## References

- [Azure Synapse Analytics](https://learn.microsoft.com/en-us/azure/synapse-analytics/overview-what-is)

## Terraform credentials

Inject `TF_VAR_sql_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-synapse-workspace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-synapse-workspace/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/azure-synapse-analytics/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/synapse/workspace 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/synapse/workspace/0.16.0/avm/res/synapse/workspace). The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $13.98 | $167.81 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
