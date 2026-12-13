# Azure Service Bus Messaging Patterns

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

> **Source**: [Azure Architecture Center — Enterprise messaging with Service Bus](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/queues-events)
> **Category**: Integration
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys **Azure Service Bus** with common enterprise messaging patterns — queues for point-to-point messaging, topics with subscriptions for pub/sub, dead-letter queues for failure handling, and RBAC-based authentication via managed identity.

## Resources Deployed

An optional integration accepts orders through API Management, fulfils them asynchronously with Logic Apps, and publishes completion events to the notifications queue. [Deploy and test enterprise orders](enterprise-orders/README.md)

- Service Bus Namespace (Standard/Premium)
- Queues: `orders` (14-day TTL, DLQ), `notifications` (7-day TTL, DLQ)
- Topic: `events` with `consumer-a` and `consumer-b` subscriptions
- Key Vault, Log Analytics, User Identity (SB Data Sender + Receiver)

## CAF Compliance

- **Naming**: `sb-`, `kv-`, `log-`, `id-`
- **Tagging**: 6 mandatory tags
- **Identity**: RBAC Data Sender + Data Receiver roles (no connection strings)
- **Monitoring**: OperationalLogs + AllMetrics → Log Analytics

## Deployment

```bash
cd integration/service-bus-messaging/terraform
terraform init && terraform apply
```

## References

- [Service Bus messaging](https://learn.microsoft.com/en-us/azure/service-bus-messaging/)
- [Queues vs topics](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-queues-topics-subscriptions)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-servicebus-namespace 0.5.0](https://registry.terraform.io/modules/Azure/avm-res-servicebus-namespace/azurerm/0.5.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/service-bus-messaging/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/service-bus/namespace 0.17.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/service-bus/namespace/0.17.2/avm/res/service-bus/namespace). The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.32 | $9.81 | $117.74 |
| Including example usage | $0.78 | $23.64 | $283.70 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
