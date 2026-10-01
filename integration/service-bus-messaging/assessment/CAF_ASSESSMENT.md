# CAF Assessment — Service Bus Messaging

**Last assessed:** 2026-10-02
**Pattern:** `integration/service-bus-messaging/`
**Source:** https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-messaging-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~63% — robust Key Vault RBAC and dynamic queues/topics, but KV network ACL is Allow-all and missing private endpoints
**Production score (hardening applied):** ~88% — hardened messaging infrastructure with private link and identity integration

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Standard Service Bus messaging tier provides reliable queue and pub/sub topic decoupling
- Dynamic entity provisioning via `for_each` ensures declarative consistency

### ❌ Gaps
- Standard tier lacks availability zone redundancy (requires Premium).
- No automated disaster recovery pairing configured.

---

## Security

### ✅ Compliant
- Key Vault configured with RBAC, purge protection, and 90-day soft-delete retention
- User-Assigned Managed Identity with least-privilege dual RBAC (`Sender` + `Receiver`)
- Diagnostic settings enabled for security and audit logs

### ❌ Gaps
- Key Vault network ACL defaults to Allow-all without IP rules.
- No Private Endpoints configured on Service Bus namespace or Key Vault.
- Service Bus namespace resource block lacks a `SystemAssigned` identity block.

---

## Cost Optimization

### ✅ Compliant
- Standard tier provides scalable messaging without high base fixed costs
- Dynamic entity generation avoids duplicate infrastructure overhead

### ❌ Gaps
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Modular separation across queues, topics, and subscriptions via `for_each`
- Centralized audit logging to Log Analytics Workspace
- Standard CAF tags defined in `locals.tf`

### ❌ Gaps
- No metric alert rules for queue depth, dead-letter message count, or server errors.

---

## Performance Efficiency

### ✅ Compliant
- Partitioned entities support high concurrent throughput
- Topic filters and subscription rules optimize message routing

### ❌ Gaps
- Standard tier throughput is constrained compared to dedicated Premium Messaging Units.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | KV network exposure | Set KV `network_acls` `default_action = "Deny"` and add private endpoint | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private endpoints | Add `azurerm_private_endpoint` for Service Bus namespace | [ ] |
| Low | Missing MI on Service Bus | Add SystemAssigned Managed Identity to `azurerm_servicebus_namespace` resource block | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~63% / ~88% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
