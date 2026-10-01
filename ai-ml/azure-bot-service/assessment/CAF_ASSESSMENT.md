# CAF Assessment — Azure Bot Service

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/azure-bot-service/`
**Source:** https://learn.microsoft.com/en-us/azure/bot-service/bot-service-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 16/29 checks passed (~55%)

---

## Reliability

### ✅ Compliant
- Application Insights integration for bot developer telemetry
- User-assigned managed identity created
- Log Analytics workspace always deployed

### ❌ Gaps
- No App Service Plan or hosting compute deployed — bot has no runtime in this pattern
- No private endpoints or VNet integration
- No availability zone configuration for hosting tier

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings routing allLogs and AllMetrics to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- Microsoft App ID passed via variable without Key Vault integration — credential exposure risk
- No VNet, NSG, or private endpoints configured
- No App Service Plan or hosting compute deployed (bot has no secured runtime)
- No RBAC role assignments for the user-assigned identity

---

## Cost Optimization

### ✅ Compliant
- Bot Channels Registration is free-tier by default
- Application Insights + Log Analytics standard pricing
- No over-provisioned resources

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No compute cost monitoring (App Service Plan not deployed in this pattern)

---

## Operational Excellence

### ✅ Compliant
- Application Insights wired to bot for developer telemetry
- Diagnostic settings on Bot Channels Registration
- Log Analytics workspace always deployed
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert rules for bot errors or channel failures

---

## Performance Efficiency

### ✅ Compliant
- Application Insights for response latency monitoring
- Bot service decoupled from hosting compute (scale independently)

### ❌ Gaps
- No App Service Plan defined — hosting compute not provisioned
- No autoscale configuration for bot runtime
- No CDN or Front Door for global bot endpoint distribution
- No load testing configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | App ID credential exposure | Store Microsoft App ID in `azurerm_key_vault_secret`; reference via Key Vault instead of plain variable |
| High | No hosting compute | Add `azurerm_service_plan` + `azurerm_linux_web_app` (Bot Framework runtime) with system-assigned identity |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No VNet integration | Add VNet integration on App Service and private endpoint for Key Vault |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for bot error rate and response time |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% | Initial assessment. Pattern is missing hosting compute — incomplete for production use without App Service or Azure Functions runtime. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This pattern deploys the Bot Channels Registration only — the bot runtime (App Service or Functions) is expected to be provided separately. The assessment reflects this incomplete state.
- The Microsoft App ID must be stored in Key Vault rather than passed as a plain Terraform variable.
