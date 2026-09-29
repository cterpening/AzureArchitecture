# Architecture — Azure Resource Graph

## Pattern
Large-scale resource inventory and compliance querying using KQL shared queries.

## Components

```
Azure Resource Manager
        │
        ▼
Resource Graph (global index)
        │
        ▼ KQL queries
Shared Queries ──▶ Portal / CLI / SDK / Workbooks
```

## Key Design Decisions

1. **Shared queries** stored as resources — version-controlled alongside IaC
2. **KQL** enables cross-subscription, cross-tenant queries at scale
3. **No agents** — Resource Graph reads from ARM directly
4. **Near real-time** — indexes update within seconds of resource changes

## Common Use Cases

| Query | Description |
|---|---|
| VM inventory | List all VMs with size and location |
| Tag compliance | Resources missing mandatory tags |
| Security posture | Resources without encryption |
| Cost attribution | Resources by cost center tag |

## Security

- Query results respect RBAC — users only see resources they have access to
- No data exfiltration risk — results filtered by caller's permissions
