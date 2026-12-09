# Azure Service Bus Messaging Patterns

> **Source**: [Azure Architecture Center — Enterprise messaging with Service Bus](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/queues-events)
> **Category**: Integration
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys **Azure Service Bus** with common enterprise messaging patterns — queues for point-to-point messaging, topics with subscriptions for pub/sub, dead-letter queues for failure handling, and RBAC-based authentication via managed identity.

## Resources Deployed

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
cd integration/service-bus-messaging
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
