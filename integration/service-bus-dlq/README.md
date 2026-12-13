# Azure Service Bus Dead Letter Queue Processing

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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
cd integration/service-bus-dlq/terraform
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

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/service-bus-dlq/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-bus/namespace 0.17.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-bus/namespace/0.17.2/avm/res/service-bus/namespace). The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.32 | $9.81 | $117.74 |
| Including example usage | $0.78 | $23.61 | $283.34 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
