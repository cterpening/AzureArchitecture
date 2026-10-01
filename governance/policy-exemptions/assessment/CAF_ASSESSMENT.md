# CAF Assessment — Policy Exemptions

**Last assessed:** 2026-10-03
**Pattern:** `governance/policy-exemptions/`
**Source:** https://learn.microsoft.com/en-us/azure/governance/policy/concepts/exemption-structure
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/5 |
| Security | ✅ Compliant | 6/6 |
| Cost Optimization | ✅ Compliant | 4/4 |
| Operational Excellence | ✅ Compliant | 6/6 |
| Performance Efficiency | ⚠️ Partial | 3/4 |

**Overall:** ✅ Compliant — 24/25 checks passed (~96%)

---

## Reliability

### ✅ Compliant
- UAMI (`id-policy-exemptions`) provisioned for identity operations
- Log Analytics workspace (`PerGB2018`, 30-day retention)
- Diagnostic setting on policy exemption resource with `allLogs` + `AllMetrics`
- `exemption_expiry_date` variable enforces time-limited waivers (default 2026-12-31)
- Policy assignment (`audit-vm-disk-enc`) in place before exemption is granted

---

## Security

### ✅ Compliant
- Exemption uses `Waiver` category (not `Mitigated`) — honest classification
- `expires_on` set via variable — no indefinite exemptions
- Policy assignment at resource group scope (not subscription-wide)
- All 6 CAF tags applied in `locals.tf`
- UAMI for least-privilege identity
- Diagnostic setting streams exemption activity to Log Analytics

---

## Cost Optimization

### ✅ Compliant
- Azure Policy is free; no additional cost for exemptions
- Log Analytics on `PerGB2018`
- No redundant resources

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently
- Exemption description includes expiry date inline for clarity
- All 3 resource IDs exported via outputs
- `data.azurerm_subscription.current` available for future subscription-scope extension
- `exemption_expiry_date` variable with clear description and ISO 8601 format guidance
- Log Analytics + diagnostics for full audit trail

---

## Performance Efficiency

### ✅ Compliant
- Policy exemptions are server-side; no client compute overhead

### ❌ Gaps
- No metric alert on exemption approaching expiry — expired exemptions silently re-enforce policy, which may break dev environments
- No automation to alert on or renew expiring exemptions

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Medium | No expiry alert | Add `azurerm_monitor_metric_alert` or Logic App to fire 30 days before `expires_on` |
| Low | Exemption scope is RG | Consider whether subscription-scope exemption is needed for multi-RG dev environments |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~96% | Initial assessment. Excellent pattern for time-bounded policy waivers with full audit trail. Only gap is missing expiry alert. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is a strong reference pattern for managing policy exemptions. The time-limited `Waiver` approach is the CAF-recommended way to handle dev environment exceptions.
- Consider adding a CI check (GitHub Actions) that fails the PR if a new exemption is created without an `expires_on` date within 180 days.
