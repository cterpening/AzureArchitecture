# Azure Event Hubs Capture to ADLS Gen2

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Event Hubs Standard namespace with Capture enabled, streaming ingested events to Azure Data Lake Storage Gen2 in Avro format. Supports configurable capture interval and size limits.

## Source
[Event Hubs Capture overview](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-capture-overview)

## Category
data

## Status
✅ implemented

## Architecture Overview
An Event Hubs namespace (Standard, 2 TUs) hosts an event hub with Capture enabled. Incoming events are automatically archived to an ADLS Gen2 container in Avro format using the block blob destination. A Log Analytics workspace captures archive and operational logs.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_eventhub_namespace` | Standard namespace with system identity |
| `azurerm_eventhub` | Event hub with Capture enabled |
| `azurerm_storage_account` | ADLS Gen2 (HNS enabled) |
| `azurerm_storage_data_lake_gen2_filesystem` | `capture` filesystem |
| `azurerm_log_analytics_workspace` | Centralised logging |
| `azurerm_monitor_diagnostic_setting` | Namespace diagnostics |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd data/event-hubs-capture/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Adjust `capture_interval_seconds` (60–900) and `capture_size_limit_bytes`
- Add a Spark/Databricks job to process Avro files in the capture filesystem
- Enable private endpoints on both the namespace and storage account

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). From the variant directory, run `terraform test -json -verbose | python ../../../scripts/check-avm-workload-plans.py` to inspect properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/event-hubs-capture/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. Check each Event Hub’s namespace ARM ID, partition count, and retention in the plan. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.24 | $189.80 | $2,277.60 |
| Including example usage | $6.70 | $203.78 | $2,445.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
