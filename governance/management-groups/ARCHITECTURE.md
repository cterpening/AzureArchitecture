# Architecture — Azure Management Groups

## Pattern
CAF enterprise-scale management group hierarchy for policy and RBAC inheritance.

## Hierarchy

```
Tenant Root Group
├── Platform
│   ├── Connectivity   (subscriptions)
│   ├── Identity       (subscriptions)
│   └── Management     (subscriptions)
├── Workloads
│   ├── Production     (subscriptions)
│   └── Non-Production (subscriptions)
├── Sandbox            (subscriptions)
└── Decommissioned     (subscriptions)
```

## Key Design Decisions

1. **Platform** — centralized services: hub VNet, DNS, AD, Log Analytics
2. **Workloads** — prod/non-prod split for policy differentiation
3. **Sandbox** — relaxed policies; no connectivity to hub
4. **Decommissioned** — quarantine zone before subscription deletion

## Policy Inheritance

- Apply `Deny public IP` at Workloads MG level
- Apply `Require tags` at Tenant Root level
- Apply `No resource creation` at Decommissioned level

## Security

- Management Groups can have Azure Policy and RBAC applied at any level
- Child scopes inherit parent assignments
- Tenant Root Group RBAC controls who can create new management groups
