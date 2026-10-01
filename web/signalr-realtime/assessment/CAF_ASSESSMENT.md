# CAF Assessment — SignalR Realtime

**Last assessed:** 2026-10-02
**Pattern:** `web/signalr-realtime/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 2/4 checks |
| Operational Excellence | ⚠️ Partial | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 15/24 total checks passed (~63%)

---

## Reliability

### ✅ Compliant
- Azure SignalR Service Standard tier (`Standard_S1`) provides high-availability SLA (99.9%).
- App Service Plan hosting Linux backend Web App for real-time orchestration.
- Application Insights integration enables rapid detection of connection failures and upstream timeouts.

### ❌ Gaps
- Single-region deployment; no multi-region SignalR failover or geo-replication configured.
- Web App runs on a Basic tier (`B1`) without auto-scaling or multi-instance redundancy.

---

## Security

### ✅ Compliant
- HTTPS enforced on Linux Web App (`https_only = true`).
- System-assigned managed identities configured for both SignalR service and Web App.
- Diagnostic logging enabled for SignalR connectivity and messaging logs (`connectivity_logs_enabled = true`).

### ❌ Gaps
- SignalR service connects via connection string rather than Managed Identity (Microsoft Entra ID authentication).
- CORS policy allows all origins (`allowed_origins = ["*"]`), opening API to unauthorized cross-origin requests.
- No private endpoints configured; SignalR service and Web App are exposed to the public internet.
- No customer-managed key (CMK) encryption enabled.

---

## Cost Optimization

### ✅ Compliant
- Standard S1 SignalR tier provides scalable real-time messaging with predictable per-unit costs.
- Linux B1 App Service Plan keeps hosting costs low for development and baseline workloads.

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold.
- No auto-scaling rules configured for SignalR units or App Service compute instances.

---

## Operational Excellence

### ✅ Compliant
- Centralized Log Analytics workspace provisioned (`azurerm_log_analytics_workspace.main`).
- Application Insights workspace-based telemetry enabled for the backend web app (`azurerm_application_insights.main`).
- Comprehensive diagnostic settings attached to SignalR service (`azurerm_monitor_diagnostic_setting.signalr`).
- Standardized tagging schema applied across all resources (`local.common_tags`).

### ❌ Gaps
- CI/CD deployment pipeline and slot configurations are not defined.

---

## Performance Efficiency

### ✅ Compliant
- Offloaded WebSocket and Server-Sent Events management from backend compute to managed SignalR service.
- Metric telemetry streaming to Log Analytics for connection count and throughput tracking (`AllMetrics`).
- Node.js LTS application stack configured on Linux Web App.

### ❌ Gaps
- Basic tier (`B1`) lacks autoscale capabilities to handle traffic spikes.
- No Redis backplane or caching layer configured for distributed state.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Insecure CORS Policy | Restrict `allowed_origins` from wildcard `*` to specific domain origins | [ ] |
| High | Key-based authentication | Migrate SignalR connection string to Managed Identity (`DefaultAzureCredential`) | [ ] |
| Medium | Public endpoint exposure | Configure Private Endpoints and VNet integration for SignalR and Web App | [ ] |
| Low | App Service scaling | Upgrade App Service Plan to `P1v3` with autoscale rules | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

_Backend Web App and SignalR service are configured in `main.tf` with Application Insights telemetry._
