# CAF Assessment — Azure Communication Services

**Last assessed:** 2026-10-02
**Pattern:** `integration/azure-communication-services/`
**Source:** https://learn.microsoft.com/en-us/azure/communication-services/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 3/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~38% — broken RG references in UAMI and diagnostics block execution
**Production score (hardening applied):** ~75% — functional and secure once references are repaired and event integration is added

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.data_location` | `"United States"` | Data residency boundary for ACS data | Region-specific |

---

## Reliability

### ✅ Compliant
- Azure Communication Services provides global managed infrastructure for voice, video, chat, and SMS
- Clean modular Terraform file structure

### ❌ Gaps
- Broken Terraform references (`.main` vs `.this`) prevent successful plan and deployment.
- No automated failover or cross-region routing configured for communication workloads.
- No health probe or metric-based alerting configured.

---

## Security

### ✅ Compliant
- Diagnostic settings configured with `allLogs` enabled for Log Analytics
- CAF standard tagging applied across resources

### ❌ Gaps
- UAMI, LAW, and diagnostic setting reference `.main` RG which does not exist (`.this` is used).
- No Private Endpoint configured; ACS service operates over public endpoints.
- Access keys are managed via manual exports rather than automated Key Vault rotation.

---

## Cost Optimization

### ✅ Compliant
- ACS operates on a pure consumption-based pricing model (per-minute, per-message)
- No compute idle capacity charges

### ❌ Gaps
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**
- Unmonitored high-volume SMS/call spikes can lead to unexpected billing.

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostic settings capturing all audit and operational logs
- CAF tags correctly declared in locals

### ❌ Gaps
- Broken resource group references prevent execution.
- Missing Event Grid System Topic for receiving real-time delivery reports and incoming call/SMS events.
- No alerts for communication delivery failures.

---

## Performance Efficiency

### ✅ Compliant
- Microsoft global network backbone handles media streaming and low-latency message delivery
- Serverless auto-scaling backend

### ❌ Gaps
- ACS data location selection must match target audience to avoid cross-geography latency.
- No local caching or client-side retry policy documented.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken Terraform references | Fix all `.main` → `.this` resource group references in UAMI, LAW, and diagnostic settings | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing event integration | Add `azurerm_eventgrid_system_topic` for ACS events (delivery reports, SMS, voice callbacks) | [ ] |
| Low | Public network exposure | Add Private Endpoint for ACS when required by compliance posture | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~38% / ~75% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
