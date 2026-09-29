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
