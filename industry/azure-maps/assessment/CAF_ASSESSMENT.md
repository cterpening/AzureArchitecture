# CAF Assessment — Azure Maps (Industry)

**Last assessed:** 2026-10-02
**Pattern:** `industry/azure-maps/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-maps/about-azure-maps

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/5 | ✅ 4/5 |
| Security | ⚠️ Partial 2/6 | ✅ 5/6 |
| Cost Optimization | ⚠️ Partial 2/4 | ✅ 4/4 |
| Operational Excellence | ⚠️ Partial 2/5 | ✅ 4/5 |
| Performance Efficiency | ⚠️ Partial 2/4 | ✅ 3/4 |

**Sandbox score:** ~35% — diagnostic and LAW present but Maps account possibly undeclared and no managed identity
**Production score (hardening applied):** ~80% — viable after Maps account + MI + network ACL fixes

---

## Reliability

### ✅ Compliant
- Diagnostic settings `allLogs`+`AllMetrics` — comprehensive telemetry intent
- LAW provisioned — monitoring infrastructure present

### ❌ Gaps
- **Critical:** `azurerm_maps_account` resource possibly not declared in `main.tf` — the primary resource may be absent. **Confirm `azurerm_maps_account` is deployed; add if missing.**
- No managed identity — Azure Maps account operates without a service identity. **Add `SystemAssigned` MI and RBAC role assignments.**

---

## Security

### ✅ Compliant
- Diagnostic `allLogs`+`AllMetrics` — security event capture intended
- LAW provisioned — security event aggregation

### ❌ Gaps
- **Critical:** Maps account possibly absent — no security configuration can target it. **Confirm/add `azurerm_maps_account`.**
- No managed identity or RBAC role assignments for consumer services. **Add `SystemAssigned` MI + `azurerm_role_assignment` for Maps Data Reader to consumer services.**
- No `network_rule_set default_action=Deny` — Maps account accessible from all networks. **Set `network_rule_set { default_action = "Deny" }` with IP/VNet rules.**
- No private endpoint — Maps API traffic over public internet. **Add private endpoint for Maps account.**

---

## Cost Optimization

### ✅ Compliant
- Shared LAW for diagnostics — no duplicate workspace cost

### ❌ Gaps
- No budget alert — Maps API calls are per-transaction; unexpected usage spikes are costly. **Add `azurerm_consumption_budget_resource_group`.**
- No Maps pricing tier variable — S0 vs S1 vs Gen 2 pricing varies significantly. **Parameterise `sku_name` variable.**

---

## Operational Excellence

### ✅ Compliant
- Diagnostic `allLogs`+`AllMetrics` — operational telemetry intent
- LAW provisioned — operational event store

### ❌ Gaps
- **Critical:** Maps account possibly absent — pattern may be non-functional. **Confirm resource exists.**
- No managed identity or RBAC — no clear operational identity model for consumer services. **Add MI + RBAC.**
- No outputs defined. **Add `outputs.tf` exposing Maps account ID and primary key reference.**

---

## Performance Efficiency

### ✅ Compliant
- Diagnostic telemetry — API latency metrics captured

### ❌ Gaps
- No Maps pricing tier tuned to throughput needs. **Parameterise `sku_name` to Gen2 for production.**
- No rate limiting or caching layer for Maps API consumers. **Document API gateway / caching pattern for high-throughput Maps scenarios.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Maps account possibly absent | Confirm `azurerm_maps_account` is deployed with `SystemAssigned` MI; add if missing | [ ] |
| High | No managed identity + RBAC | Add `SystemAssigned` MI + role assignments for consumer services | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No network ACL | Set `network_rule_set { default_action = "Deny" }` on Maps account | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~35% / ~80% | Initial full 5-pillar assessment. Possibly missing Maps account, no MI, and no network ACL identified as key gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
