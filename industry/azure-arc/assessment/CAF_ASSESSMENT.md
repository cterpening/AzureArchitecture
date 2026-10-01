# CAF Assessment — Azure Arc (Industry)

**Last assessed:** 2026-10-02
**Pattern:** `industry/azure-arc/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-arc/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 4/5 | ✅ 5/5 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 3/4 | ✅ 4/4 |

**Sandbox score:** ~58% — solid RBAC and solution deployment; deprecated MMA agent and missing budget alert reduce score
**Production score (hardening applied):** ~87% — strong compliance after AMA migration and private endpoint

---

## Reliability

### ✅ Compliant
- RBAC role assignments for Arc onboarding UAMI scoped to RG and LAW — least-privilege identity
- VMInsights + ChangeTracking + UpdateManagement solutions deployed — comprehensive operational coverage
- Structured multi-file layout with `policy.tf` — separation of concerns
- LAW provisioned — monitoring infrastructure present

### ❌ Gaps
- MMA (Microsoft Monitoring Agent) extension used — MMA is deprecated and will stop receiving updates. **Replace MMA extension with AMA (Azure Monitor Agent) + Data Collection Rule.**

---

## Security

### ✅ Compliant
- RBAC role assignments scoped to RG and LAW — least-privilege Arc onboarding identity
- KV provisioned — secrets management available
- ChangeTracking solution deployed — detects configuration drift on Arc machines
- Structured `policy.tf` — governance policies expressed as code

### ❌ Gaps
- MMA agent deprecated — security patches may stop being delivered. **Replace MMA with AMA + DCR immediately.**
- No private endpoint for KV — Key Vault traffic over public internet. **Add `azurerm_private_endpoint` for KV.**
- Diagnostic setting only covers KV — Arc machines have no resource-level diagnostic capability via standard `azurerm_monitor_diagnostic_setting`. **Add `azurerm_monitor_diagnostic_setting` for Arc machine connectivity status where provider supports it.**

---

## Cost Optimization

### ✅ Compliant
- RBAC scoped to RG and LAW — minimal identity overhead
- Centralised LAW for all solutions — avoids per-solution workspace costs
- Solutions reuse existing LAW — no duplicate workspace provisioning

### ❌ Gaps
- No budget alert — Arc machine licensing + solution ingestion costs scale with machine count. **Add `azurerm_consumption_budget_resource_group`.**
- MMA → AMA migration may change LAW ingestion costs. **Assess DCR data collection scope to control ingestion cost before migrating.**

---

## Operational Excellence

### ✅ Compliant
- Structured multi-file layout with `policy.tf` — policies managed as code
- RBAC role assignments — consistent onboarding model
- VMInsights + ChangeTracking + UpdateManagement — comprehensive operational tool suite
- LAW centralised — single operational data store

### ❌ Gaps
- MMA deprecated — maintenance burden increases as MMA reaches end-of-support. **Migrate to AMA + DCR.**
- No outputs defined for Arc machine resource IDs. **Add `outputs.tf` with Arc machine IDs for downstream automation.**

---

## Performance Efficiency

### ✅ Compliant
- RBAC scoped to RG/LAW — minimal overhead per onboarded machine
- Solutions deployed to shared LAW — no query fragmentation across multiple workspaces
- VMInsights — performance metrics (CPU, memory, disk, network) captured for all Arc machines

### ❌ Gaps
- MMA agent has higher per-agent resource overhead than AMA. **AMA migration will reduce agent CPU/memory footprint on Arc machines.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | MMA agent deprecated | Replace MMA extension with AMA (Azure Monitor Agent) + `azurerm_monitor_data_collection_rule` | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No private endpoint for KV | Add `azurerm_private_endpoint` for Key Vault | [ ] |
| Low | No Arc machine diagnostic setting | Add `azurerm_monitor_diagnostic_setting` for Arc machine connectivity status where provider supports it | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / ~87% | Initial full 5-pillar assessment. Deprecated MMA agent, budget alert, and KV private endpoint gaps identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The MMA agent (`OmsAgentForLinux`/`MicrosoftMonitoringAgent`) is being retired — its retirement date has been announced. Any Arc machines using MMA will lose data collection at that date. AMA migration requires a DCR (`azurerm_monitor_data_collection_rule`) and a DCR association (`azurerm_monitor_data_collection_rule_association`) per Arc machine.
- VMInsights, ChangeTracking, and UpdateManagement solutions work with both MMA and AMA but have different configuration paths — verify solution compatibility before migrating.
- Arc machine diagnostic settings are limited at the resource provider level — not all telemetry categories available for Azure VMs are available for Arc machines. Verify supported categories in the AzureRM provider documentation before adding diagnostic settings.
