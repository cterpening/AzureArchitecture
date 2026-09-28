# Architecture: Azure Service Health + Alerts

## Design Decisions

### Subscription Scope
Service Health alerts are always subscription-scoped — they report Azure platform health, not individual resource health. The `scopes` parameter must reference the subscription ID.

### Three Alert Tiers
- **Incident**: Active outages requiring immediate attention
- **Maintenance**: Planned changes that may cause service interruption
- **Informational/ActionRequired**: Advisories, deprecation notices, customer actions needed

### Empty Services = All Services
Leaving `monitored_services` empty monitors all Azure services. For focused alerting, specify services like `["Azure Kubernetes Service", "Azure SQL Database"]` to reduce noise.

### Why Not Resource Health Alerts?
Resource Health alerts (not deployed here) monitor individual resource availability. Service Health monitors the Azure platform itself. Both should be deployed together for complete coverage.

## Event Flow

```
Azure Platform Event
   │  (outage, maintenance, advisory)
   │
   ▼
Azure Activity Log
   │  (category: ServiceHealth)
   │
   ▼
Activity Log Alert Rule
   │  criteria: category=ServiceHealth, incidentType=Incident|Maintenance|Informational
   │
   ▼
Action Group (ag-svchealth-dev)
   │
   ├─ Email: ops-team@example.com
   └─ [webhook, SMS, ITSM...]
```

## Alert Coverage Matrix

| Scenario | Alert Fired | Urgency |
|---|---|---|
| Azure SQL Database outage in eastus2 | ✅ Service Issue | High |
| Planned VM maintenance window | ✅ Maintenance | Medium |
| AKS API deprecation notice | ✅ Advisory | Low |
| Individual VM unhealthy | ❌ (needs Resource Health alert) | N/A |
| Application error spike | ❌ (needs Metric/Log alert) | N/A |

## Integration Architecture

```
Service Health Alerts
   │
   ├─ Email (this pattern) ── ops-team@example.com
   │
   ├─ Webhook ── Logic App ── ServiceNow ticket (post-deploy)
   │
   └─ Webhook ── PagerDuty ── on-call rotation (post-deploy)
```

## Security Architecture

| Control | Implementation |
|---|---|
| Alert management | `Monitoring Contributor` role |
| Notification routing | Action Group (auditable) |
| No data access | Service Health alerts are read-only metadata |
| CAF tagging | All 6 mandatory tags applied |
