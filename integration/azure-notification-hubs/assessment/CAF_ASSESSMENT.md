# CAF Assessment — Azure Notification Hubs

**Last assessed:** 2026-10-02
**Pattern:** `integration/azure-notification-hubs/`
**Source:** https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 2/7 | ⚠️ Partial 4/7 |
| Security | ⚠️ Partial 3/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~35% — broken `.main` references throughout and Free SKU lacks SLA
**Production score (hardening applied):** ~77% — production-ready with Standard SKU, fixed references, and Key Vault PNS credentials

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Notification Hubs provides cross-platform push notification engine across iOS, Android, Windows, and Web
- Namespace and Hub resources properly decoupled

### ❌ Gaps
- All `.main` references are broken (UAMI, LAW, diagnostic setting target non-existent `.main` resources).
- Free SKU has no SLA and is restricted in push volume (capped at 500 active devices).
- No multi-region DR pairing or geo-redundancy configured.

---

## Security

### ✅ Compliant
- Diagnostic settings structure declared for monitoring security events
- Standard CAF tagging defined in locals

### ❌ Gaps
- Broken Terraform references prevent deployment.
- Platform Notification System (PNS) credentials (APNS certificates, FCM keys) are missing and not backed by Key Vault.
- Shared Access Policy authorization rules exposed via root connection strings.

---

## Cost Optimization

### ✅ Compliant
- Free SKU incurs zero baseline cost for dev/test evaluation

### ❌ Gaps
- Free tier lacks SLA and push capacity; must upgrade to Standard for production.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Dedicated namespace and hub architecture
- Standard tagging applied across resources

### ❌ Gaps
- Diagnostic settings and UAMI fail to deploy due to broken `.main` resource references.
- No metric alerts for push outcome drops (PNS throttle, bad device tokens, channel errors).

---

## Performance Efficiency

### ✅ Compliant
- Standard SKU scales to millions of concurrent push notifications with low latency
- Broadcast and tag-based targeted push distribution capabilities

### ❌ Gaps
- Free SKU is throughput-throttled and limited in concurrency.
- Telemetry export and registration management not optimized.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken Terraform references | Fix all `.main` → `.this` resource references in UAMI, LAW, and diagnostic settings | [ ] |
| High | Free SKU SLA limitation | Upgrade to Standard SKU for 99.9% SLA and 10M pushes/month capacity | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing PNS credential configuration | Add APNS/FCM credentials via `azurerm_notification_hub_authorization_rule` backed by Key Vault secrets | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~35% / ~77% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
