# Architecture: Azure Monitor Alerts + Action Groups

## Design Decisions

### Three Alert Types
This pattern demonstrates the three primary Azure Monitor alert types:
1. **Metric Alerts** — real-time, near-zero latency evaluation against platform metrics
2. **Activity Log Alerts** — detect control-plane events (create/update/delete operations)
3. **Log Query Alerts (Scheduled Query Rules v2)** — Kusto queries over ingested telemetry

### Common Alert Schema
All email receivers use `use_common_alert_schema = true` to ensure a consistent JSON payload format regardless of alert type. This simplifies webhook/automation processing.

### Scheduled Query Rules v2
The `azurerm_monitor_scheduled_query_rules_alert_v2` resource is used (not the deprecated v1). It supports cross-workspace queries and stateful alerting.

## Alert Architecture

```
                  ┌─────────────────────────────────┐
                  │    Azure Monitor Alert Pipeline   │
                  └─────────────────────────────────┘
                              │
         ┌────────────────────┼────────────────────┐
         ▼                    ▼                    ▼
  Metric Alert        Activity Log Alert    Log Query Alert
  (Percentage CPU)    (RG Delete event)    (Error count > 10)
  Frequency: 5m       Near real-time       Frequency: 5m
  Window: 5m                               Window: 5m
  Severity: 2         Severity: 2          Severity: 2
         │                    │                    │
         └────────────────────┴────────────────────┘
                              │
                              ▼
                     Action Group (ag-monitor-dev)
                      ├─ Email: ops-team@example.com
                      └─ [Add webhook, SMS, ITSM...]
```

## Log Query Alert Query

```kusto
AzureDiagnostics
| where Level == "Error"
| summarize ErrorCount = count()
| where ErrorCount > 10
```

This query fires when more than 10 error-level entries appear in the 5-minute evaluation window.

## Alert Severity Levels

| Level | Value | Meaning |
|---|---|---|
| Critical | 0 | Immediate action required |
| Error | 1 | Service degraded |
| Warning | 2 | Service at risk |
| Informational | 3 | FYI, no action needed |
| Verbose | 4 | Diagnostic detail |

## Security Architecture

| Control | Implementation |
|---|---|
| Notification routing | Email via Action Group (common alert schema) |
| Access control | `Monitoring Contributor` role for alert management |
| Log access | `Log Analytics Reader` role for query access |
| Audit | All alert state changes logged in Azure Activity Log |
| CAF tagging | All 6 mandatory tags applied |

## Scaling the Alert Pattern

- For 10+ teams: use separate Action Groups per team with scoped alert rules
- For ITSM integration: add Logic App receiver to Action Group → ServiceNow/Jira ticket
- For auto-remediation: add Automation Runbook receiver to Action Group
- For cross-subscription: deploy Action Group in central ops subscription; reference via resource ID
