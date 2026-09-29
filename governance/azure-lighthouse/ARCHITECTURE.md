# Architecture — Azure Lighthouse (CSP Delegation)

## Pattern #150

## Overview
Azure Lighthouse creates a cross-tenant delegation allowing MSP/CSP engineers to manage customer subscriptions without requiring guest accounts. Authorisations define which roles the managing principal receives in the customer tenant.

## Component Diagram
```
  MSP / CSP Tenant                   Customer Tenant
  ──────────────────────             ──────────────────────────
  Security Group / Users             Subscription / RG
  (managing_principal_id)   ──────►  Reader role (audit)
                                     Contributor role (ops)

  Registration Definition   ──────►  Registration Assignment
  (defines authorization)            (activates delegation)
```

## Key Design Decisions
- **Subscription scope** grants full workload visibility; limit to RG scope for narrower access
- **Reader + Contributor** split enables read-only audit role and operational team separation
- **Lighthouse vs B2B guests**: Lighthouse is the recommended pattern — no guest account required in customer tenant

## Security Controls
- Delegations are auditable in Azure Activity Log
- MSP access is visible to customer in Azure portal under "Service providers"
- Eligible authorizations (PIM) can restrict elevated access to JIT windows

## CAF Tagging
All resources carry: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.
