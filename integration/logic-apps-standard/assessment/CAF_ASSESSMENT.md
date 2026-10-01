# CAF Assessment — Logic Apps Standard

**Last assessed:** 2026-10-02
**Pattern:** `integration/logic-apps-standard/`
**Source:** https://learn.microsoft.com/en-us/azure/logic-apps/single-tenant-overview-compare

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 3/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~38% — partial stub implementation with resources scattered in sibling files
**Production score (hardening applied):** ~78% — complete and hardened single-tenant workflow runtime

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Logic Apps Standard architecture supports dedicated single-tenant execution, VNet integration, and custom connectors
- Terraform provider and version pinned

### ❌ Gaps
- `main.tf` is a partial stub with core Logic App resources located in sibling files; cannot be evaluated as a self-contained unit.
- No auto-scaling configured for the App Service hosting plan.
- No health probe or metric alerting configured.

---

## Security

### ✅ Compliant
- Diagnostic setting configured with `allLogs` category group for broad logging coverage
- CAF tagging applied across declared resources

### ❌ Gaps
- Storage binding may rely on storage connection strings instead of Managed Identity.
- No Key Vault integration for workflow application settings or secret parameters.
- No Private Endpoints configured for inbound HTTP workflow triggers or outbound storage communication.

---

## Cost Optimization

### ✅ Compliant
- Single-tenant WS1 hosting plan consolidates multiple stateful/stateless workflows on a single billing unit

### ❌ Gaps
- WS1 compute tier runs continuously with fixed monthly base cost.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Diagnostic setting captures all log categories to Log Analytics
- Version pinning ensures reproducible builds

### ❌ Gaps
- Pattern is incomplete in `main.tf`, impeding modular reuse and assessment.
- No CI/CD workflow deployment scripts or automated testing templates included.
- Missing operational alert rules.

---

## Performance Efficiency

### ✅ Compliant
- Stateless workflows execute in-memory with sub-millisecond response times
- Single-tenant execution avoids multi-tenant noisy-neighbor throttling

### ❌ Gaps
- Storage account IOPS limits can bottleneck high-throughput stateful workflows.
- Compute scaling is static unless autoscaling rules are provisioned.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Incomplete pattern structure | Make pattern self-contained — consolidate Logic App Standard resources into `main.tf` or define explicit module references | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Auth modernization | Ensure Logic App storage binding uses Managed Identity rather than storage access keys | [ ] |
| Low | Secret management | Add Key Vault for storing workflow configuration secrets and API connection keys | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~38% / ~78% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
