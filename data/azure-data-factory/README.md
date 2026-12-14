# Azure Data Factory

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #186 — Serverless data integration and ETL/ELT pipelines with Azure Data Factory.

## Overview

Azure Data Factory provides cloud-scale data movement, transformation, and orchestration. System-assigned identity enables secure access to data stores.

The optional private finance profile runs a closed SQL batch through a self-hosted integration runtime and lands it in ADLS Gen2. It deploys five private endpoints, private DNS and an Entra-only SQL source. [Configure and verify private ingestion](hardened/README.md)

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Data Factory | `Microsoft.DataFactory/factories` | ETL/ELT pipelines |

## References

- [Azure Data Factory overview](https://learn.microsoft.com/en-us/azure/data-factory/introduction)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-datafactory-factory 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-datafactory-factory/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/azure-data-factory/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/data-factory/factory 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/data-factory/factory/0.14.0/avm/res/data-factory/factory).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.82 | $24.80 | $297.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
