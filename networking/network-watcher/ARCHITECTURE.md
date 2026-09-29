# Architecture — Azure Network Watcher

## Pattern #147

## Overview
Network Watcher is a regional network monitoring service. NSG Flow Logs capture 5-tuple flow information for all traffic passing through NSGs. Traffic Analytics aggregates and enriches these logs in Log Analytics, enabling topology maps and anomaly detection.

## Component Diagram
```
┌────────────────────────────────────────────────────────┐
│  Resource Group                                        │
│                                                        │
│  [ NSG ] → [ NSG Flow Log v2 ]                         │
│                  │                                     │
│                  ├─ Raw Avro → [ Storage Account ]      │
│                  │              (30-day retention)      │
│                  │                                     │
│                  └─ Traffic Analytics                   │
│                         │                              │
│                         ▼                              │
│                [ Log Analytics Workspace ]              │
│                  - Top talkers                         │
│                  - Blocked flows                       │
│                  - Topology                            │
└────────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Flow Log v2** includes application gateway and BYOL metadata
- **Traffic Analytics 10-min interval** provides near-real-time insight
- **30-day retention** balances compliance and cost

## Security Controls
- Storage account TLS 1.2 enforced; public blob access disabled
- Network Watcher deployed by subscription automatically in some regions — this explicit deployment ensures tagging and naming compliance
- Log Analytics workspace controls access to flow log analytics

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
