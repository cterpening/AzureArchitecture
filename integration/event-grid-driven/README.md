# Azure Event Grid Event-Driven Architecture

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Implements the [Azure Event Grid event-driven architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven) pattern — Event Grid custom topic for orders, Event Grid Domain for fan-out, Service Bus queue as delivery target, Azure Function App as event processor, and diagnostic logs to Log Analytics.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven>
- **Article Title**: Event-driven architecture style

## Category

`integration`

## Status

✅ implemented

## Architecture Overview

- **Event Grid Custom Topic** (CloudEvents v1.0) — `orders` topic for producer publishing
- **Event Grid Domain** — `inventory` domain topic for fan-out to multiple consumers
- **Event Grid Event Subscription** — native Terraform routes `inventory.updated` and `inventory.low` from the domain to the Service Bus queue with a maximum of 30 delivery attempts
- **Service Bus Standard** — `inventory-updates` queue as reliable delivery target
- **Azure Function App** (Linux/Node 22, Consumption Y1) — serverless event processor
- **Log Analytics** — Event Grid domain delivery failure logs and metrics

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Event Grid Topic | `evgt-orders-<project>-<suffix>` | CloudEvents v1.0 |
| Event Grid Domain | `evgd-<project>-<env>-<suffix>` | Fan-out |
| Service Bus Namespace | `sb-<project>-<env>-<suffix>` | Standard SKU |
| Service Bus Queue | `inventory-updates` | 10 max deliveries |
| Function App | `func-<project>-<env>-<suffix>` | Consumption Y1 |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.EventGrid`, `Microsoft.ServiceBus`, `Microsoft.Web` providers registered

## Usage — Terraform

```bash
cd integration/event-grid-driven/terraform
terraform init
terraform plan -var="project_name=myevg" -var="environment=dev"
terraform apply -var="project_name=myevg" -var="environment=dev"
```

## Security Considerations

- Native Terraform grants the domain's system-assigned identity `Azure Service Bus Data Sender` on the namespace. The event subscription configures the queue destination and leaves `delivery_identity` unset.
- Service Bus queue with dead-letter after 10 failed deliveries

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.32 | $9.81 | $117.74 |
| Including example usage | $0.82 | $24.99 | $299.83 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Event Grid: ~$0.60/million operations (first 100K free/month)
- Service Bus Standard: ~$10/month base
- Function App Consumption: first 1M executions free

## Known Gaps

- Dead-letter event subscription storage account not configured
- Private endpoint for Event Grid and Service Bus not included
- Event Grid push delivery vs pull (MQTT) not demonstrated

The Linux Consumption plan uses Node.js 22, the last supported major on Y1. Set `ARM_SUBSCRIPTION_ID` for the native AzureRM 5.16.0 provider. Test the function package on Node 22 before updating an existing host. See [Functions language support](https://learn.microsoft.com/en-us/azure/azure-functions/supported-languages).

When upgrading from AzureRM 4, review a state-backed plan for the same domain scope, `inventory-updates` queue ARM ID, event filters and 1,440-minute lifetime. The Function storage account retains the 4.x setting that allows individual containers to opt into public access. [AzureRM upgrade notes](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-servicebus-namespace 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-servicebus-namespace/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/event-grid-driven/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-grid/topic 0.10.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-grid/topic/0.10.0/avm/res/event-grid/topic). The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.
