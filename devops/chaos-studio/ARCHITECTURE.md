# Architecture — Azure Chaos Studio

## Pattern
Resilience testing platform using controlled fault injection to find weaknesses before production.

## Components

```
┌──────────────────────────────────────────────────┐
│                Chaos Studio                       │
│                                                   │
│  Experiment                                       │
│  ┌─────────┐   Step 1                            │
│  │ Branch  │──▶ Fault: Network Delay / VM Stop   │
│  └─────────┘                                     │
│                                                   │
│  Targets ──▶ VMs, AKS, App Service, SQL, etc.    │
└──────────────────────────────────────────────────┘
```

## Key Design Decisions

1. **System-assigned identity** — experiment runs with least-privilege RBAC
2. **Selectors** — group targets dynamically by resource ID or tags
3. **Steps & branches** — parallel or sequential fault injection
4. **Capabilities** — enable only specific fault types per resource

## Security

- Managed identity scoped to target resources only
- Experiment runs in isolation; no access to unrelated resources
- Audit logs in Azure Monitor
