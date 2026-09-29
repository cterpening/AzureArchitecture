# Architecture — Azure Cost Management + Budgets

## Pattern #149

## Overview
Azure Cost Management budgets provide proactive spend alerts before resources consume their full allocation. Budgets apply to subscription, resource group, or management group scopes and support threshold-based email/webhook notifications.

## Component Diagram
```
┌────────────────────────────────────────────────────────┐
│  Resource Group                                        │
│                                                        │
│  [ Monthly Budget ($1,000 / month) ]                   │
│          │                                             │
│          ├─ 80% Forecasted → email: finops@contoso.com │
│          │                                             │
│          └─ 100% Actual    → email: finops@contoso.com │
│                                                        │
└────────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Forecasted threshold** alerts before spend is incurred (ML-based projection)
- **Actual threshold** alerts on confirmed spend
- **Resource group scope** provides workload-level spend visibility

## Security Controls
- Budget alerts use email — no Action Group RBAC required for notification delivery
- Cost Management is read-only for `Cost Management Reader` role

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
