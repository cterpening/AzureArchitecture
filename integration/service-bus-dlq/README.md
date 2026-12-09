# Azure Service Bus Dead Letter Queue Processing

## Summary
Azure Service Bus Standard namespace with an `orders` queue and a `dlq-processor` queue. Messages that exceed the max delivery count or TTL are automatically routed to the built-in DLQ, and a separate processor queue handles re-drive logic.

## Source
[Service Bus dead-letter queues](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-dead-letter-queues)

## Category
integration

## Status
✅ implemented

## Architecture Overview
An `orders` queue accepts incoming messages with a 14-day TTL and DLQ on expiration enabled. A consumer application processes messages; if delivery fails `maxDeliveryCount` times, the message moves to the built-in DLQ. A separate `dlq-processor` queue receives re-driven messages for investigation.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_servicebus_namespace` | Standard namespace with system identity |
| `azurerm_servicebus_queue` (orders) | Primary queue with DLQ enabled |
| `azurerm_servicebus_queue` (dlq-processor) | Processor queue for DLQ re-drive |
| `azurerm_log_analytics_workspace` | Centralised logging |
| `azurerm_monitor_diagnostic_setting` | Namespace diagnostics |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd integration/service-bus-dlq
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Increase `max_delivery_count` for idempotent consumers
- Add Azure Functions trigger on the DLQ for automated alerting
- Upgrade to Premium SKU for virtual network isolation

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-servicebus-namespace 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-servicebus-namespace/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
