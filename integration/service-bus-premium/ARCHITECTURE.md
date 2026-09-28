# Architecture — Pattern #106: Azure Service Bus Premium (Sessions + Dead-Letter)

## Design

The Premium tier provides hardware-isolated messaging units, enabling predictable throughput, large messages (up to 100 MB), and VNET integration. Sessions ensure ordered, exactly-once delivery for the orders workflow. Dead-letter queues capture unprocessable messages for inspection.

## Component Diagram

```
  Producers
  ┌────────────┐    ┌────────────────────────────────────────────┐
  │  Order Svc │───►│  Service Bus Namespace (Premium)           │
  └────────────┘    │                                            │
  ┌────────────┐    │  ┌──────────────┐  ┌──────────────────┐   │
  │  Notif Svc │───►│  │ orders queue │  │notifications     │   │
  └────────────┘    │  │ (sessions)   │  │queue             │   │
  ┌────────────┐    │  └──────┬───────┘  └──────────────────┘   │
  │  Event Pub │───►│         │DLQ                               │
  └────────────┘    │  ┌──────▼───────┐                         │
                    │  │ events topic │                         │
                    │  └──────┬───────┘                         │
                    │         │                                  │
                    │  ┌──────▼────────┐                        │
                    │  │ analytics-sub │                        │
                    │  └───────────────┘                        │
                    └────────────────────────────────────────────┘
                                │
                    ┌───────────▼────────────┐
                    │  Log Analytics         │
                    │  (OperationalLogs,     │
                    │   RuntimeAuditLogs)    │
                    └────────────────────────┘
```

## Security Model

| Concern | Control |
|---|---|
| Authentication | Local auth disabled — AAD/MSI only |
| Transport | TLS 1.2 minimum |
| Identity | System-assigned MSI on namespace |
| Isolation | Premium dedicated capacity (no noisy neighbours) |

## Key Design Decisions

- **Sessions on orders queue**: Guarantees FIFO processing per session ID (e.g., per customer order).
- **enable_partitioning=false**: Premium namespaces use dedicated capacity, making partitioning unnecessary.
- **dead_lettering_on_message_expiration**: Expired messages move to DLQ for reprocessing rather than silent discard.
- **capacity=1**: Single messaging unit; scale to 2/4/8/16 for higher throughput.
