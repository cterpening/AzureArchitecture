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
