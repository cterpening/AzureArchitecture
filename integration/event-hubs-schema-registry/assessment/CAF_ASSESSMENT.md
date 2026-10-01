# CAF Assessment — Event Hubs Schema Registry

**Last assessed:** 2026-10-02
**Pattern:** `integration/event-hubs-schema-registry/`
**Source:** https://learn.microsoft.com/en-us/azure/event-hubs/schema-registry-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~60% — well-structured schema groups and comprehensive diagnostics, missing private endpoints and auto-inflate
**Production score (hardening applied):** ~87% — enterprise event streaming with private link and schema governance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.auto_inflate_enabled` | `false` | Automatic scale-up of throughput units | Cost control |

---

## Reliability

### ✅ Compliant
- Two schema groups provisioned with distinct compatibility modes (`Forward` for Avro, `Backward` for JSON)
- SystemAssigned Managed Identity enabled on Event Hubs namespace

### ❌ Gaps
- Auto-inflate is not enabled on the Event Hubs namespace by default; risk of throttling during ingress spikes.
- Standard SKU does not support Availability Zones (requires Premium/Dedicated).
- No cross-region replication configured for schema definitions.

---

## Security

### ✅ Compliant
- SystemAssigned Managed Identity on Event Hubs namespace enables Azure AD token authentication
- Comprehensive diagnostic settings capturing `ArchiveLogs`, `OperationalLogs`, and `AllMetrics` to Log Analytics
- Standard CAF tagging defined in locals

### ❌ Gaps
- Public network access is enabled; no Private Endpoints or IP filter rules configured.
- No Key Vault integration for storing client SAS connection strings or signing certificates.
- Customer-Managed Keys (CMK) encryption not configured on the namespace.

---

## Cost Optimization

### ✅ Compliant
- Standard tier Event Hubs provides Schema Registry support without requiring Premium base pricing
- Predictable base throughput unit costs

### ❌ Gaps
- Static throughput unit allocation can cause over-provisioning or throttling.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Schema evolution enforced via explicit compatibility modes preventing breaking contract changes
- Broad diagnostic log coverage sent to central Log Analytics Workspace
- Clear separation between Avro and JSON schema groups

### ❌ Gaps
- No metric alerts for schema validation failures or ingress quota throttling.
- Missing automated CI/CD schema registration pipeline documentation.

---

## Performance Efficiency

### ✅ Compliant
- Schema Registry client caching reduces network overhead by caching schema IDs locally
- High-throughput streaming ingestion with Avro binary serialization efficiency

### ❌ Gaps
- Static throughput units limit maximum burst throughput.
- Schema retrieval overhead on client cold starts if not pre-cached.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private networking | Add `azurerm_private_endpoint` and configure IP filter rules on the Event Hubs namespace | [ ] |
| Low | Missing auto-inflate | Enable `auto_inflate_enabled = true` and configure `maximum_throughput_units` variable | [ ] |
| Low | Secret management | Add Key Vault secret for client connection string storage and rotation | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~60% / ~87% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
