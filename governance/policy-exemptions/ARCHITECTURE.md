# Architecture — Azure Policy Exemptions

## Pattern #148

## Overview
Azure Policy Exemptions allow specific resource scopes to be excluded from policy compliance without removing the policy assignment. Exemptions support `Waiver` (understanding the non-compliance is acceptable) and `Mitigation` (compensating controls exist) categories.

## Component Diagram
```
┌────────────────────────────────────────────────────────┐
│  Subscription / Management Group                       │
│                                                        │
│  [ Policy Initiative / Definition ]                    │
│          │                                             │
│          │ assigned to                                 │
│          ▼                                             │
│  [ Resource Group Scope ]                              │
│          │                                             │
│          │ exemption (Waiver, expiry date)             │
│          ▼                                             │
│  [ Resource Group is excluded from evaluation ]        │
└────────────────────────────────────────────────────────┘
```

## Key Design Decisions
- **Waiver** category used for dev environments during migration windows
- **Expiry date** enforces automatic re-evaluation after the exemption lapses
- Exemptions are audited in the Azure Policy compliance dashboard

## Security Controls
- Exemptions require `Resource Policy Contributor` or `Owner`
- All exemptions are visible in Azure Policy compliance and Activity Log
- Expiry dates prevent indefinite bypass of controls

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
