# CAF Assessment — Azure Service Bus Geo-DR

**Last assessed:** 2026-10-02
**Pattern:** `integration/azure-service-bus-geo-dr/`
**Source:** https://learn.microsoft.com/en-us/azure/service-bus-messaging/service-bus-geo-dr

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 5/7 | ✅ 7/7 |
| Security | ⚠️ Partial 4/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 3/7 | ✅ 6/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~55% — strong DR pairing topology broken by invalid RG references and missing private endpoints
**Production score (hardening applied):** ~88% — resilient enterprise messaging with private endpoints and dual monitoring

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.primary_location` | `"eastus"` | Primary region for Service Bus namespace | Region-specific |
| `var.secondary_location` | `"westus2"` | Secondary region for Geo-DR pairing | Region-specific |

---

## Reliability

### ✅ Compliant
- Geo-DR pairing correctly configured via `azurerm_servicebus_namespace_disaster_recovery_config` with alias connection string
- Premium SKU deployed on both primary and secondary namespaces (mandatory requirement for Geo-DR)
- SystemAssigned Managed Identity enabled on both namespaces

### ❌ Gaps
- Geo-DR alias handles metadata replication only; message data replication requires active client forwarding or partition synchronization.
- No automated failover detection/triggering workflow defined.

---

## Security

### ✅ Compliant
- SystemAssigned Managed Identity on both namespaces for Azure AD-based access control
- Premium tier provides isolated compute resources and network perimeter capabilities
- CAF standard tagging applied across all paired resources

### ❌ Gaps
- LAW and diagnostic settings reference `azurerm_resource_group.main` which does not exist (RGs are `.primary` and `.secondary`).
- No Private Endpoints configured despite Premium SKU supporting private networking.
- Public network access is enabled on both primary and secondary namespaces.

---

## Cost Optimization

### ✅ Compliant
- Premium messaging unit scaling ensures predictable performance and throughput capacity
- Dual namespace footprint sized identically for clean failover

### ❌ Gaps
- Premium SKU incurs continuous baseline messaging unit cost in both regions.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Alias endpoint decouples client applications from physical regional namespace connection strings
- Disaster recovery config resource automated via Terraform

### ❌ Gaps
- Broken resource group references in LAW and diagnostic settings prevent deployment.
- Diagnostic settings configured only on primary; secondary namespace lacks diagnostic settings.
- No metric alerts for namespace lag or failover status.

---

## Performance Efficiency

### ✅ Compliant
- Premium tier provides dedicated CPU and memory capacity with zero noisy-neighbor interference
- Low latency message ingestion and queue processing

### ❌ Gaps
- Cross-region failover requires DNS propagation time for the Geo-DR alias.
- Capacity units (MUs) are static (1 MU); auto-scale messaging units not configured.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken Terraform references | Fix `.main` → `.primary` resource group references in LAW and diagnostic setting | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private endpoints | Add `azurerm_private_endpoint` for both primary and secondary Service Bus namespaces | [ ] |
| Low | Missing secondary diagnostics | Add diagnostic settings for the secondary Service Bus namespace to ensure post-failover visibility | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% / ~88% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
