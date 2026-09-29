# Architecture — Azure Monitor Workbooks

## Pattern #146

## Overview
Azure Monitor Workbooks combine Log Analytics KQL, metrics, parameters, and markdown in a flexible canvas. They support cross-resource queries for fleet-wide visibility and can be shared across teams.

## Component Diagram
```
┌───────────────────────────────────────────────────┐
│  Resource Group                                   │
│                                                   │
│  ┌─────────────────────────────────┐              │
│  │  Log Analytics Workspace        │              │
│  │  - Platform logs from all       │              │
│  │    linked resources             │              │
│  └────────────┬────────────────────┘              │
│               │  KQL data source                  │
│  ┌────────────▼────────────────────┐              │
│  │  Shared Workbook                │              │
│  │  - Time range parameter         │              │
│  │  - Health overview section      │              │
│  │  - Extensible with KQL tiles    │              │
│  └─────────────────────────────────┘              │
└───────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Shared workbook** visible to all members with `Monitoring Reader` in the RG
- **Pinned GUID** for the workbook name enables infrastructure-as-code idempotency
- **PerGB2018 workspace** aligns retention to cost optimisation requirements

## Security Controls
- Workbooks are read-only for `Monitoring Reader` role
- Data access governed by Log Analytics workspace RBAC

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
