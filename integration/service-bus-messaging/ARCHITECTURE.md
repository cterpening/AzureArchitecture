# Architecture Decision Record — Azure Service Bus Messaging Patterns

## Status
Implemented

## Key Decisions

### AD-001: Queues + Topics Pattern
Queues for point-to-point (orders, notifications); topics with subscriptions for pub/sub event fan-out.

### AD-002: Dead-Letter Queues Enabled
Both queues have DLQ enabled — failed messages are captured for inspection and replay.

### AD-003: RBAC Data Roles
No connection strings. Managed identity uses Azure Service Bus Data Sender + Data Receiver.

### AD-004: Patterns Not Available
- Standard SKU: no VNet integration, no geo-disaster recovery
- Premium SKU required for private endpoints and geo-DR

## References
- [Service Bus dead-letter queue](https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-dead-letter-queues)
- [RBAC for Service Bus](https://learn.microsoft.com/en-us/azure/service-bus-messaging/authenticate-application)

---
*Made with IBM Bob — Azure Architecture Accelerator*
