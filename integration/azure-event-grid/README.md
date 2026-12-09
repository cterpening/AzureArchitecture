# Azure Event Grid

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

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventgrid-topic 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventgrid-topic/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
