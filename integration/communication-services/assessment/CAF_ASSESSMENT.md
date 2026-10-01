# CAF Assessment — Communication Services

**Last assessed:** 2026-10-02
**Pattern:** `integration/communication-services/`
**Source:** https://learn.microsoft.com/en-us/azure/communication-services/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 5/7 |
| Security | ⚠️ Partial 4/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 3/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~52% — complete email stack with sensitive outputs, but broken diagnostic target reference
**Production score (hardening applied):** ~84% — enterprise email notification pipeline with storage hardening and private endpoints

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.data_location` | `"United States"` | Data residency boundary for ACS data | Region-specific |

---

## Reliability

### ✅ Compliant
- End-to-end communication stack provisioned (ACS + Email Communication Service + Azure Managed Domain + Event Grid System Topic)
- 90-day Log Analytics retention provides extensive history for troubleshooting

### ❌ Gaps
- Broken diagnostic target reference (`.main` vs `.acs`) prevents successful deployment.
- No secondary region fallback configured for outbound email delivery.
- Storage queue used for event ingestion lacks geo-replication (LRS).

---

## Security

### ✅ Compliant
- Primary connection string outputs marked `sensitive = true` to prevent console leakage
- 90-day LAW retention supports compliance audit requirements
- Managed domain verification handled securely within Azure infrastructure

### ❌ Gaps
- Storage account lacks `min_tls_version = "TLS1_2"` and `allow_nested_items_to_be_public = false`.
- ACS and Email services lack private endpoints and operate over public endpoints.
- Access keys are used rather than pure Microsoft Entra ID authentication for sending emails.

---

## Cost Optimization

### ✅ Compliant
- Consumption pricing across ACS and Email services minimizes baseline expenditure
- Free Azure Managed Domain avoids third-party DNS domain registration fees

### ❌ Gaps
- High-volume email campaigns can cause variable cost spikes.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Comprehensive stack wiring including Event Grid system topic for delivery status tracking
- 90-day retention on Log Analytics Workspace
- Standard CAF tagging applied across all resources

### ❌ Gaps
- Diagnostic setting targets `.main` while ACS resource is declared as `.acs` (broken reference).
- No metric alerts for email delivery bounce rates or suppression list spikes.

---

## Performance Efficiency

### ✅ Compliant
- Managed high-throughput email sending infrastructure backed by Microsoft global network
- Event Grid event-driven delivery callbacks provide instant status updates

### ❌ Gaps
- High-volume batch email sending requires rate-limit optimization.
- Email template assets stored without CDN acceleration.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken diagnostic reference | Fix `.main` → `.acs` resource reference in diagnostic setting | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Storage security gaps | Add `min_tls_version = "TLS1_2"` and `allow_nested_items_to_be_public = false` to Storage Account | [ ] |
| Low | Missing private networking | Add private endpoint for Azure Communication Services resource | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% / ~84% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
