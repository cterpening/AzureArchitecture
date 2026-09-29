# Architecture — Azure Service Bus Dead Letter Queue Processing

## Pattern #145

## Overview
Service Bus DLQ is a sub-queue automatically created alongside every queue. Messages that cannot be processed within `maxDeliveryCount` attempts, or that expire before delivery, are moved to the DLQ for inspection and remediation.

## Component Diagram
```
┌────────────────────────────────────────────────────┐
│  Resource Group                                    │
│                                                    │
│  Producer → [ orders queue ]                       │
│                  │                                 │
│                  │  maxDelivery / TTL exceeded      │
│                  ▼                                 │
│             [ orders/$DeadLetterQueue ]             │
│                  │                                 │
│                  │  re-drive                       │
│                  ▼                                 │
│           [ dlq-processor queue ]                  │
│                  │                                 │
│                  ▼                                 │
│          DLQ Processor Function / App              │
│                                                    │
│  [ Log Analytics Workspace ]                       │
└────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Standard SKU** supports sessions, DLQ, and basic features at low cost
- **Separate processor queue** enables replay without modifying the primary queue
- **System-assigned identity** enables passwordless publish/subscribe via RBAC

## Security Controls
- Managed identity for application access (no SAS keys)
- Diagnostic logs capture operational and IP filtering events
- Lock duration prevents duplicate processing during message visibility window

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
