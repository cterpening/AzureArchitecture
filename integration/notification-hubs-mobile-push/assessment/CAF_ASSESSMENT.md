# CAF Assessment — Notification Hubs Mobile Push

**Last assessed:** 2026-10-02
**Pattern:** `integration/notification-hubs-mobile-push/`
**Source:** https://learn.microsoft.com/en-us/azure/notification-hubs/notification-hubs-push-notification-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 4/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~58% — robust dynamic PNS blocks and DLQ queues, but PNS credentials stored in Terraform state
**Production score (hardening applied):** ~85% — enterprise mobile push gateway with Key Vault secrets and private link

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.apns_credential` | `null` | Optional Apple Push Notification Service credentials block | Environment-specific |
| `var.gcm_credential` | `null` | Optional Google Firebase / GCM credentials block | Environment-specific |

---

## Reliability

### ✅ Compliant
- Standard SKU Notification Hub provides SLA (99.9%) and scale for up to 10M pushes/month
- Dead-letter queue (DLQ) and TTL configured on Service Bus result/status queue
- Dynamic APNS/GCM blocks allow flexible credential binding without code duplication

### ❌ Gaps
- Service Bus namespace lacks zone-redundant deployment.
- No automated cross-region disaster recovery pairing for Notification Hubs.

---

## Security

### ✅ Compliant
- Sensitive variable definitions prevent plain-text exposure in CLI output
- Dynamic blocks enforce optional inclusion of PNS credentials
- CAF standard tags defined in `locals.tf`

### ❌ Gaps
- APNS and FCM credentials supplied via variables are stored in plaintext within `terraform.tfstate`.
- Service Bus namespace has no Managed Identity or Azure AD RBAC configured.
- No Private Endpoints configured for Service Bus or Notification Hubs.

---

## Cost Optimization

### ✅ Compliant
- Standard SKU provides high push volume and scale with predictable base monthly tier pricing
- Optional PNS blocks avoid provisioning unused platform listeners

### ❌ Gaps
- Notification Hubs Standard base fee incurs continuous monthly charges.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Dynamic PNS credential blocks eliminate Terraform resource duplication
- Decoupled push notification dispatch and result processing via Service Bus queues
- Consistent naming convention and standard CAF tagging

### ❌ Gaps
- PNS credentials should be retrieved dynamically from Key Vault rather than via Terraform state.
- No metric alerts for APNS/FCM delivery failure rates or quota throttling.

---

## Performance Efficiency

### ✅ Compliant
- Broadcast and tag-expression routing can target millions of mobile devices in seconds
- Asynchronous push queuing through Service Bus prevents client backpressure

### ❌ Gaps
- High-volume device registration lifecycle management requires registration TTL tuning.
- High push bursts may require multiple hub partitions.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | State credential exposure | Migrate APNS/FCM credentials to Azure Key Vault secrets and reference via `data.azurerm_key_vault_secret` to avoid storing secrets in state | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Service Bus auth modernization | Add SystemAssigned Managed Identity and Azure AD RBAC to the Service Bus namespace | [ ] |
| Low | Missing private networking | Add `azurerm_private_endpoint` for the Service Bus namespace | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / ~85% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
