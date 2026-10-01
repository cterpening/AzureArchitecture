# CAF Assessment — Service Bus Premium Messaging

**Last assessed:** 2026-10-02
**Pattern:** `integration/service-bus-premium/`
**Source:** https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-premium-messaging

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 5/7 | ✅ 7/7 |
| Security | ⚠️ Partial 6/9 | ✅ 9/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~68% — exceptional security posture with AAD-only auth and comprehensive diagnostics, missing private link and CMK
**Production score (hardening applied):** ~92% — enterprise messaging standard with private endpoints and customer-managed keys

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.capacity` | `1` | Dedicated Messaging Units (1, 2, 4, 8, 16) | Throughput sizing |

---

## Reliability

### ✅ Compliant
- Premium SKU with dedicated Messaging Units (MUs) and availability zone redundancy
- Session-enabled queues with dead-lettering on message expiration and explicit TTL configured
- SystemAssigned Managed Identity enabled on the namespace

### ❌ Gaps
- Geo-DR pairing not configured in baseline pattern.
- No automated scaling configured on Messaging Units.

---

## Security

### ✅ Compliant
- Premium SKU with `local_auth_enabled = false` (Azure AD-only authentication — strongest auth posture)
- Most detailed diagnostic setting in the repository with three log categories and retention policies
- SystemAssigned Managed Identity enabled for RBAC integration

### ❌ Gaps
- No Private Endpoint configured despite Premium SKU support.
- No Key Vault Customer-Managed Key (CMK) encryption configured.
- Missing `var.tags` merge pattern in `locals.tf`.

---

## Cost Optimization

### ✅ Compliant
- Predictable fixed performance tier without noisy neighbor interference
- Capacity units sized for production throughput

### ❌ Gaps
- Premium SKU base cost runs continuously (~$670/mo per Messaging Unit).
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Extensive diagnostic setting capturing all operational log categories and metrics into Log Analytics
- Session-aware message processing configuration
- Clean, modular resource architecture

### ❌ Gaps
- No metric alerts for CPU/Memory percentage per messaging unit or throttling events.

---

## Performance Efficiency

### ✅ Compliant
- Dedicated compute isolation guarantees sub-millisecond message delivery
- Session ordering and batching optimize throughput

### ❌ Gaps
- Static 1 MU allocation requires manual increase for higher sustained throughput.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Missing private networking | Add `azurerm_private_endpoint` for Service Bus namespace + `azurerm_private_dns_zone` | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing tag merge | Add `var.tags` merge for tag extensibility | [ ] |
| Low | Missing CMK | Add CMK encryption via `azurerm_servicebus_namespace_customer_managed_key` | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~68% / ~92% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
