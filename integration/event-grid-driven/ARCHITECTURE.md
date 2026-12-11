# Architecture — Azure Event Grid Event-Driven Architecture

## Design Goals

| Goal | Mechanism |
|---|---|
| Decoupled event publishing | Event Grid custom topic (CloudEvents v1.0) |
| Fan-out to multiple consumers | Event Grid Domain with domain topics |
| Reliable delivery | Service Bus queue with 30-attempt retry |
| Serverless processing | Azure Function (Consumption Y1) |
| Observability | Delivery failure logs → Log Analytics |

## Event Flow Diagram

```
Event Producers
(apps, services)
      │
      │ HTTP POST (CloudEvent)
      ▼
┌─────────────────────────────────┐
│  Event Grid Custom Topic        │
│  evgt-orders-<project>          │
│  CloudEvents v1.0               │
└───────────────┬─────────────────┘
                │ Push subscription
                ▼
┌─────────────────────────────────┐
│  Event Grid Domain              │
│  evgd-<project>-<env>           │
│  domain topic: inventory        │
└───────────────┬─────────────────┘
                │ Event Subscription (SB endpoint)
                │ Filtered: inventory.updated, inventory.low
                │ Retry: 30 attempts, 1440 min TTL
                ▼
┌─────────────────────────────────┐
│  Service Bus Queue              │
│  inventory-updates              │
│  Max deliveries: 10             │
└───────────────┬─────────────────┘
                │ SB trigger
                ▼
┌─────────────────────────────────┐
│  Azure Function App             │
│  func-<project>-<env>           │
│  Node 22, Consumption Y1        │
└─────────────────────────────────┘
```

## Retry and Dead-Letter Strategy

| Stage | Behavior |
|---|---|
| Event Grid retry | 30 attempts with exponential backoff (up to 1440 min) |
| Service Bus dead-letter | After 10 failed delivery attempts |
| Function error | Exception → message abandoned → DLQ |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
