# Architecture — Pattern #110: Azure Monitor Baseline

## Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| App Insights mode | Workspace-based | Unified KQL queries across logs and traces |
| CPU alert scope | `resourceGroup().id` | Covers all VMs without per-VM alert rules |
| Log alert engine | `scheduledQueryRules@2023-03-15-preview` | Full KQL flexibility for 5xx detection |
| Alert schema | Common Alert Schema | Consistent payload across all receivers |
| Retention | 90 days (default) | Balances cost with compliance baseline |
| Action Group location | `global` | Required for action groups |

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────┐
│                    Resource Group                        │
│                                                          │
│  ┌─────────────────────┐   ┌──────────────────────────┐ │
│  │  Application        │   │  Log Analytics           │ │
│  │  Insights           │──►│  Workspace               │ │
│  │  appi-<base>        │   │  log-<base>              │ │
│  └─────────────────────┘   └──────────┬───────────────┘ │
│                                       │                  │
│              ┌────────────────────────┤                  │
│              │                        │                  │
│  ┌───────────▼──────────┐  ┌──────────▼──────────────┐ │
│  │  CPU Metric Alert    │  │  HTTP 5xx Log Alert     │ │
│  │  alert-cpu-<base>    │  │  alert-http5xx-<base>   │ │
│  │  (RG scope, >80%)    │  │  (KQL, count>=threshold)│ │
│  └───────────┬──────────┘  └──────────┬──────────────┘ │
│              │                        │                  │
│              └───────────┬────────────┘                  │
│                          ▼                               │
│              ┌───────────────────────┐                  │
│              │  Action Group         │                  │
│              │  ag-<base>            │                  │
│              │  [email: alertEmail]  │                  │
│              └───────────────────────┘                  │
└─────────────────────────────────────────────────────────┘
```

## CAF Tags

| Tag | Value |
|---|---|
| `Project` | `<projectName>` |
| `Environment` | `<environment>` |
| `Owner` | `<owner>` |
| `CostCenter` | `<costCenter>` |
| `ManagedBy` | `Bicep` |
| `Pattern` | `azure-monitor-baseline` |
