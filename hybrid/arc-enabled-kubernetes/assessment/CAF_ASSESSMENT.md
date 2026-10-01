# CAF Assessment — Arc-Enabled Kubernetes

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/arc-enabled-kubernetes/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/6 | ✅ 5/6 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~68% — strong operational pattern with Flux GitOps and granular logging; empty certificate default blocks registration
**Production score (hardening applied):** ~88% — strong compliance after certificate provision and Azure Policy extension

---

## Reliability

### ✅ Compliant
- Flux GitOps extension deployed alongside Arc cluster — continuous reconciliation of desired state
- Granular log categories (AuditAdmin, Guard) with per-category retention — targeted observability
- Full outputs + validated variables — safe operator experience
- `random_string` suffix — avoids naming collisions in shared environments

### ❌ Gaps
- **Critical:** `agent_public_key_certificate` defaults to `""` — Arc cluster will not register with Azure without a valid public key certificate. **Provide real base64-encoded public key from Arc onboarding script.**
- No Azure Policy extension alongside Flux — governance posture enforcement missing for connected cluster.

---

## Security

### ✅ Compliant
- `SystemAssigned` MI on Arc cluster + Flux extension — no stored credentials
- Granular log categories (AuditAdmin, Guard) — security-relevant events captured with per-category retention
- Flux GitOps extension — declarative config prevents config drift
- Validated variables — misconfiguration caught at plan time

### ❌ Gaps
- **Critical:** Empty `agent_public_key_certificate` default — cluster will register with no valid agent certificate, which blocks all Arc connectivity. **Must provide real certificate from `az connectedk8s connect` onboarding output.**
- No Azure Policy extension — governance compliance for Arc cluster policies not enforced. **Add Azure Policy extension alongside Flux.**
- No private endpoint for Arc connectivity — Arc agent traffic to Azure over public internet. **Evaluate private link for Arc for private cluster scenarios.**

---

## Cost Optimization

### ✅ Compliant
- `random_string` suffix avoids resource re-creation cost from naming collisions
- Per-category retention tuning — store only what's needed, reduce LAW ingestion cost
- Validated variables — prevents accidental over-provisioned resource deployment

### ❌ Gaps
- No budget alert — Arc cluster management fees apply per connected cluster per month. **Add `azurerm_consumption_budget_resource_group`.**
- Flux extension incurs agent resource consumption on the cluster — document expected overhead. **Add resource request/limit guidance in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- `SystemAssigned` MI on both Arc cluster and Flux extension — consistent identity model
- Granular log categories with per-category retention — operationally tunable observability
- Flux GitOps extension — automated configuration reconciliation
- Full outputs — downstream automation surface
- Validated variables + `random_string` suffix — robust operator experience

### ❌ Gaps
- Empty `agent_public_key_certificate` default will cause deployment to appear to succeed but the cluster will not connect. **Fail fast with a variable `validation` block requiring a non-empty certificate value.**

---

## Performance Efficiency

### ✅ Compliant
- `SystemAssigned` MI — low-latency credential resolution
- Per-category log retention — avoids LAW query performance degradation from log volume
- Flux GitOps — fast convergence to desired state without manual intervention
- `random_string` suffix — avoids naming collision re-creation latency

### ❌ Gaps
- No Flux sync interval tuning — default sync frequency may be too high for large GitOps repos. **Parameterise Flux `sync_interval_in_seconds` in variables.tf.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Empty `agent_public_key_certificate` default | Provide real base64-encoded public key from Arc onboarding script; add variable validation requiring non-empty value | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No Azure Policy extension | Add Azure Policy extension resource alongside Flux extension | [ ] |
| Low | No private endpoint for Arc connectivity | Add private link configuration for Arc agent traffic in private cluster scenarios | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~68% / ~88% | Initial full 5-pillar assessment. Empty certificate default and Azure Policy extension gap identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `agent_public_key_certificate` value is generated by the `az connectedk8s connect` CLI command during cluster onboarding. It is the base64-encoded public key that Azure uses to authenticate the Arc agent. Without a valid value, the Terraform resource may create the Azure-side resource but the on-premises cluster will never connect.
- A variable `validation` block (`condition = length(var.agent_public_key_certificate) > 0`) will provide a clear error at plan time rather than a silent runtime failure.
- The Azure Policy extension for Arc-enabled Kubernetes is separate from the Azure Policy service — it installs the `azure-policy` and `gatekeeper` components on the cluster to enforce Azure Policy definitions as OPA constraints.
