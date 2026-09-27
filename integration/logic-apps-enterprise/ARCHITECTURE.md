# Architecture — Azure Logic Apps Enterprise Integration

## Design Goals

| Goal | Mechanism |
|---|---|
| Serverless workflow orchestration | Logic Apps Standard (WS1 plan) |
| Asynchronous decoupling | Service Bus topics + subscriptions |
| B2B/EDI/XML processing | Integration Account (Basic SKU) |
| Credential-free access | System-assigned MI + RBAC on Service Bus |
| Observability | App Insights + Service Bus operational logs |

## Integration Architecture

```
External Systems / APIs
         │
         ▼ HTTP trigger or Service Bus trigger
┌────────────────────────────────────────┐
│  Logic Apps Standard                   │
│  logic-<project>-<env>                 │
│  - Stateful workflows (long-running)   │
│  - Built-in connectors (HTTP, SB, SQL) │
│  - System-assigned managed identity    │
└──────────┬─────────────────────────────┘
           │ Send / Receive (RBAC)
           ▼
┌────────────────────────────────────────┐
│  Service Bus Standard                  │
│  sb-<project>-<env>                    │
│  ├── Topic: orders                     │
│  │     └── Subscription: fulfillment   │
│  └── Topic: notifications              │
└────────────────────────────────────────┘

┌────────────────────────────────────────┐
│  Integration Account (Basic)           │
│  - B2B partners                        │
│  - EDI schemas (X12, EDIFACT)          │
│  - XML maps (XSLT)                     │
│  - Assemblies and certificates         │
└────────────────────────────────────────┘
```

## Workflow Patterns

| Pattern | Mechanism |
|---|---|
| Request-Reply | HTTP trigger → Logic App → HTTP response |
| Pub/Sub fan-out | Logic App publishes to Service Bus topic |
| Competing consumers | Multiple Logic App instances subscribe to same topic |
| B2B EDI | AS2/X12/EDIFACT decode/encode via Integration Account |
| Scheduled orchestration | Recurrence trigger |

## Security Design

| Control | Implementation |
|---|---|
| Service Bus access | RBAC Sender + Receiver (no connection strings) |
| Storage access | Access key in app settings (replace with MI for prod) |
| Identity | Logic Apps Standard system-assigned MI |

## CAF Tag Compliance

All resources carry the 6 mandatory CAF tags.
