# Architecture — Azure Advisor + Recommendations

## Pattern
Automated notification pipeline for Azure Advisor recommendations using Monitor alerts.

## Components

```
Azure Advisor (built-in)
       │
       ▼ Recommendation event
Activity Log
       │
       ▼
Activity Log Alert ──▶ Action Group ──▶ Email
```

## Recommendation Categories

| Category | Examples |
|---|---|
| Cost | Idle VMs, reserved instance opportunities |
| Security | MFA, JIT access, encryption gaps |
| Reliability | Availability sets, backup gaps |
| Performance | Slow queries, throttled storage |
| Operational Excellence | Policy compliance, resource health |

## Key Design Decisions

1. The global **Activity Log alert** matches all `Recommendation` events in the starter's resource group.
2. The **action group** sends each matching alert to the configured email receiver.
3. The native Terraform starter provisions a **Log Analytics workspace**. Storing subscription Activity Log events there requires a separate export.

## Security

- Alerts scoped to resource group — extend to subscription for org-wide coverage
- Action group email only; add secure webhook for PagerDuty / Teams
