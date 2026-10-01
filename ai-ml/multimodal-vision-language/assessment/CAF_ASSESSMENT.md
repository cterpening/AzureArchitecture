# CAF Assessment — Multimodal Vision Language

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/multimodal-vision-language/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-services/openai/concepts/gpt-with-vision
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/6 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 19/33 checks passed (~58%)

---

## Reliability

### ✅ Compliant
- Full multimodal architecture (OpenAI GPT-4o, Computer Vision, Speech, APIM)
- APIM system-assigned managed identity integration with Key Vault via RBAC
- Log Analytics workspace always deployed

### ❌ Gaps
- No VNet or private endpoints — all AI services and APIM publicly accessible
- APIM deployed in Developer SKU without VNet integration
- Vision and Speech accounts lack private endpoint protection
- No availability zone configuration

---

## Security

### ✅ Compliant
- APIM system-assigned managed identity with Key Vault Secrets User RBAC
- Key Vault with RBAC authorization and purge protection
- Diagnostic settings on OpenAI and APIM to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No VNet, NSG, or private endpoints — all services publicly accessible
- APIM in Developer SKU (no VNet mode; public exposure)
- Vision, Speech, and Storage accounts lack diagnostic settings
- OpenAI and Vision network ACLs set to Allow (no deny rule)
- Storage account lacks network ACL deny

---

## Cost Optimization

### ✅ Compliant
- Standard SKU on all AI services
- OpenAI model capacity variable-driven
- APIM Developer SKU (cost-appropriate for sandbox)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No token quota alerts on OpenAI or Computer Vision call volume
- APIM Developer SKU has no SLA — Premium SKU required for production (significant cost increase)

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on OpenAI and APIM
- Log Analytics workspace always deployed
- All 6 CAF tags present and consistently applied
- Key Vault RBAC authorization mode

### ❌ Gaps
- Diagnostic coverage partial — Vision, Speech, and Storage accounts not covered

---

## Performance Efficiency

### ✅ Compliant
- APIM consolidates multiple AI service calls behind a single endpoint
- Separate AI accounts for Vision, Speech, and Language (no noisy neighbour)
- Key Vault CSI-style integration avoids runtime secret fetching overhead

### ❌ Gaps
- No APIM caching policy for repeated identical requests
- No autoscale on APIM (Developer SKU does not support scale-out)
- Vision and Speech latency unmonitored

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| High | No network isolation | Add VNet, subnets, private endpoints for OpenAI, Computer Vision, Speech; set APIM to Internal VNet mode (requires Standard/Premium SKU) |
| Medium | Missing diagnostics | Add `azurerm_monitor_diagnostic_setting` for Computer Vision, Speech, and Storage accounts |
| Medium | APIM SKU for production | Upgrade to Standard or Premium SKU for VNet integration and SLA |
| Low | No APIM caching | Add APIM caching policy for idempotent vision/language requests |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% | Initial assessment. Strong APIM + Key Vault integration; network isolation, partial diagnostics, and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- APIM Developer SKU is appropriate for sandbox but must be upgraded to Standard or Premium for production VNet integration.
- The APIM + Key Vault RBAC pattern (system-assigned identity → Secrets User) is an excellent model to replicate in other patterns.
- Completing diagnostic settings coverage for Vision and Speech is a low-effort, high-value improvement.
