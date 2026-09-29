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
Activity Log Alert ──▶ Action Group ──▶ Email / Webhook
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

1. **Activity Log Alert** on `category=Recommendation` — fires for all Advisor items
2. **Action Group** routes to email; extend with webhook/PagerDuty for production
3. **Log Analytics** stores alert history for trend analysis

## Security

- Alerts scoped to resource group — extend to subscription for org-wide coverage
- Action group email only; add secure webhook for PagerDuty / Teams
