# Azure Event Grid

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #192 — Event-driven architecture using Azure Event Grid topics and subscriptions.

## Overview

Azure Event Grid is a fully managed event routing service. This pattern deploys an Event Grid topic with a storage queue subscription for event-driven messaging.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Event Grid Topic | `Microsoft.EventGrid/topics` | Event source |
| Storage Account | `Microsoft.Storage/storageAccounts` | Queue target |
| Event Subscription | `azurerm_eventgrid_event_subscription` | Route to queue |

## References

- [Azure Event Grid overview](https://learn.microsoft.com/en-us/azure/event-grid/overview)

## Terraform with Azure Verified Modules

After initialization, run the repository-level `python scripts/avm_terraform_plans.py integration/azure-event-grid/AVM_Terraform` command to inspect properties inside the published module.

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventgrid-topic 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventgrid-topic/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/azure-event-grid/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-grid/topic 0.10.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-grid/topic/0.10.0/avm/res/event-grid/topic). The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.48 | $14.54 | $174.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
