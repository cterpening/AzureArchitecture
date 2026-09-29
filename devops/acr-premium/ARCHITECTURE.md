# Architecture — Azure Container Registry Premium (Geo-Replication)

## Pattern #141

## Overview
ACR Premium provides enterprise-grade container image storage with native geo-replication, content trust, and private endpoint support. Geo-replication ensures registry data is replicated across Azure regions to reduce latency for distributed deployments.

## Component Diagram
```
┌──────────────────────────────────────────────────┐
│  Resource Group                                   │
│                                                   │
│  ┌──────────────────────────────────┐             │
│  │  ACR Premium (primary region)    │             │
│  │  - System-assigned identity      │             │
│  │  - Admin user disabled           │             │
│  └────────────┬─────────────────────┘             │
│               │ geo-replication                   │
│  ┌────────────▼─────────────────────┐             │
│  │  Replica — westus2               │             │
│  │  Replica — northeurope           │             │
│  └──────────────────────────────────┘             │
│                                                   │
│  ┌──────────────────────────────────┐             │
│  │  Log Analytics Workspace         │             │
│  │  - Login events                  │             │
│  │  - Repository events             │             │
│  └──────────────────────────────────┘             │
└──────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Premium SKU** required for geo-replication and private endpoint features
- **System-assigned identity** used for pull authentication from AKS/ACA via workload identity or RBAC
- **Admin disabled** to enforce managed identity or service principal auth
- **Diagnostic settings** capture audit-critical login and repository events

## Security Controls
- No admin credentials; access via `AcrPull`/`AcrPush` RBAC roles
- Managed identity enables passwordless pulls
- Diagnostic logs forwarded to centralised workspace

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
