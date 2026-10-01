# CAF Assessment — Event Grid MQTT Broker

**Last assessed:** 2026-10-02
**Pattern:** `integration/event-grid-mqtt/`
**Source:** https://learn.microsoft.com/en-us/azure/event-grid/mqtt-support

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 5/7 |
| Security | ⚠️ Partial 4/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ⚠️ Partial 2/7 | ✅ 6/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~45% — broken diagnostic references and RG name mismatch in UAI
**Production score (hardening applied):** ~80% — secure IoT MQTT messaging with certificate auth and private networking

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Event Grid MQTT broker provides bi-directional publish/subscribe messaging at IoT scale
- Native session persistence and message buffering for disconnected clients

### ❌ Gaps
- Broken Terraform references (`.main` vs `.rg`) prevent deployment.
- ARM template workaround for Event Grid MQTT features creates state management drift risks.
- No automated failover or cross-region broker redundancy.

---

## Security

### ✅ Compliant
- Granular topic-space and permission-binding model enforces least-privilege pub/sub RBAC
- MQTT client group configuration uses dynamic attribute-based queries for secure client segmentation
- TLS 1.2+ enforced for all MQTT connections (port 8883)

### ❌ Gaps
- Diagnostic setting references a non-existent native Terraform resource (broken reference).
- UAI references the wrong resource group name (`.main` instead of `.rg`).
- No Key Vault integration for managing X.509 client certificate authorities or thumbprints.
- No Private Endpoints configured for the Event Grid namespace.

---

## Cost Optimization

### ✅ Compliant
- Pure consumption billing based on active MQTT connection-hours and message units
- No base cluster compute fees

### ❌ Gaps
- High-frequency telemetry bursts from thousands of IoT devices can scale throughput unit costs.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Detailed topic-space and client group permission models defined in infrastructure code
- CAF standard tagging applied

### ❌ Gaps
- Diagnostic settings fail deployment due to invalid resource references.
- No metric alerts for client authentication failures or dropped MQTT packets.

---

## Performance Efficiency

### ✅ Compliant
- High-concurrency MQTT broker supports massive device fleets with minimal latency
- Direct cloud-to-device and device-to-cloud telemetry routing

### ❌ Gaps
- Throughput unit limits must be monitored and adjusted as device fleet expands.
- Client connection reconnect storms can cause throttling without exponential backoff.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken Terraform references | Fix UAI resource group reference (`.main` → `.rg`) and correct diagnostic setting target | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private networking | Add private endpoint for the Event Grid namespace | [ ] |
| Low | Certificate management | Add Key Vault integration for managing CA certificates and client authentication thumbprints | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~45% / ~80% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
