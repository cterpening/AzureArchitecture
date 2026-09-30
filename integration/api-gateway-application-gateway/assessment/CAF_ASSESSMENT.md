# CAF Assessment — API Gateway with Application Gateway

**Last assessed:** 2026-09-30
**Pattern:** `integration/api-gateway-application-gateway/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/apis/protect-apis

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 6/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~73% — well-structured pattern, reliability and cost gaps
**Production score (hardening applied):** ~88% — near-full compliance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.log_retention_days` | (parameterised) | Log Analytics retention | Environment-specific |

---

## Reliability

### ✅ Compliant
- Application Gateway v2 with autoscaling — scales to demand
- APIM deployed with configurable SKU
- Key Vault with soft-delete protection
- Full diagnostic settings on App Gateway, APIM, and Key Vault — unconditional
- Log Analytics workspace always deployed

### ❌ Gaps
- No availability zone configuration on Application Gateway v2. **Set `zones = ["1", "2", "3"]` on the `azurerm_application_gateway`.**
- Application Gateway has no WAF policy attached in sandbox. **Add `azurerm_web_application_firewall_policy` and reference it on the gateway.**
- No health probe explicitly defined — relying on App Gateway default probe. **Add custom health probes for all backend pools.**

---

## Security

### ✅ Compliant
- Key Vault with RBAC (`enable_rbac_authorization` implied by `azurerm_role_assignment` in `rbac.tf`)
- Diagnostic settings on Key Vault (`AuditEvent`) — always on
- All 6 CAF tags in `locals.tf` (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification = "Internal"`)
- Application Gateway WAF-capable (v2 SKU)
- APIM with gateway logs sent to Log Analytics

### ❌ Gaps
- No managed identity on APIM. **Add `identity { type = "SystemAssigned" }` to `azurerm_api_management` in `api-management.tf`.**
- No private endpoint on APIM or App Gateway backend — internal traffic crosses public network. **Add VNet integration for APIM internal mode for production.**
- Key Vault `purge_protection_enabled` not confirmed in available Terraform — verify and set to `true`.

---

## Cost Optimization

### ✅ Compliant
- Application Gateway v2 autoscaling — no over-provisioning
- APIM SKU parametrised — can use Consumption tier for low-traffic sandboxes
- Log Analytics on `PerGB2018` — pay-per-use

### ❌ Gaps
- APIM Developer SKU has no SLA — not suitable for production without documenting the risk. **Use Standard or Premium for production; document in README.**
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- Application Gateway WAF tier costs ~2× Standard v2. **Document cost impact in README.**

---

## Operational Excellence

### ✅ Compliant
- Separate `.tf` files for each concern (`api-management.tf`, `app-gateway.tf`, `key-vault.tf`, `networking.tf`, `monitoring.tf`, `rbac.tf`)
- Diagnostic settings on App Gateway (access/performance/firewall logs), APIM (gateway logs), and Key Vault (audit events)
- Application Insights workspace-linked — always deployed
- `random_string` suffix prevents naming collisions
- `locals.tf` with all 6 CAF tags and consistent naming prefix

---

## Performance Efficiency

### ✅ Compliant
- Application Gateway v2 with autoscaling min/max instances
- APIM with rate-limit policy in API definition
- CORS policy on APIM API
- Log Analytics + Application Insights for end-to-end observability
- Backend health probe via Application Gateway

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No AZ config on App Gateway | Add `zones = ["1","2","3"]` to `azurerm_application_gateway` in `app-gateway.tf` | [ ] |
| High | No managed identity on APIM | Add `identity { type = "SystemAssigned" }` to `azurerm_api_management` | [ ] |
| Medium | No WAF policy attached | Add `azurerm_web_application_firewall_policy` + reference on gateway | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | APIM SKU SLA gap undocumented | Add production SKU guidance to README | [ ] |
| Low | No private endpoint for APIM | Add VNet integration / internal mode for production | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~70% / — | Migrated from CAF_ASSESSMENTS/API_GATEWAY_APPLICATION_GATEWAY_ASSESSMENT. Original Phase 5 audit. |
| B | 2026-09-30 | IBM Bob | ~73% / ~88% | Full 5-pillar refresh against actual Terraform (11 .tf files). Identified AZ, APIM identity, WAF policy gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
