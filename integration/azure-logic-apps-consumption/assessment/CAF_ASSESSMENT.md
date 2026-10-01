# CAF Assessment — Azure Logic Apps Consumption

**Last assessed:** 2026-10-02
**Pattern:** `integration/azure-logic-apps-consumption/`
**Source:** https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 3/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~38% — broken diagnostic references and missing LAW prevent deployment
**Production score (hardening applied):** ~76% — stable serverless integration with dedicated LAW and managed secrets

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Consumption Logic Apps feature multi-tenant built-in high availability across Azure infrastructure
- Native retry policies for outbound HTTP and connector actions

### ❌ Gaps
- Broken Terraform references (`.main` vs `.this`) cause plan/apply failures.
- Multi-tenant Consumption plan has no dedicated SLA and can experience cold starts.
- No automated run failure alerting configured.

---

## Security

### ✅ Compliant
- SystemAssigned Managed Identity enabled on the Logic App workflow
- CAF tags defined in `locals.tf` including `DataClassification = "Internal"`
- HTTPS enforced for HTTP triggers

### ❌ Gaps
- Diagnostic setting targets `.main` while Logic App is named `.this` (broken reference).
- No Key Vault integration for managing connector credentials or API keys.
- HTTP trigger URL contains shared access signature (SAS) token in plaintext.

---

## Cost Optimization

### ✅ Compliant
- Serverless pay-per-execution model charges only when triggers and actions run
- Zero idle hosting cost

### ❌ Gaps
- High-frequency polling triggers can generate unexpectedly high execution costs.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Clean minimal workflow structure
- CAF tagging applied to all resources

### ❌ Gaps
- Log Analytics Workspace is not provisioned or wired properly to the workflow.
- No alert rules for workflow execution failures or trigger failures.
- No CI/CD export/deployment workflow definition included.

---

## Performance Efficiency

### ✅ Compliant
- Automatic scale-out to handle workload bursts without manual intervention
- Asynchronous execution pattern support

### ❌ Gaps
- Multi-tenant execution throughput limits and connector throttling limits apply.
- No caching or batching optimization for high-volume inputs.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken Terraform reference | Fix `.main` → `.this` resource reference in diagnostic setting | [ ] |
| High | Missing dedicated LAW | Add `azurerm_log_analytics_workspace` and wire diagnostic settings unconditionally | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Credential management | Add Key Vault for storing managed connector credentials and workflow secrets | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~38% / ~76% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
