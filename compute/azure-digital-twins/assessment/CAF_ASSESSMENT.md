# CAF Assessment — Azure Digital Twins

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-digital-twins/`
**Source:** https://learn.microsoft.com/en-us/azure/digital-twins/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/28 checks passed (~57%)

---

## Reliability

### ✅ Compliant
- System-assigned managed identity on Digital Twins instance
- Event Hub for downstream event routing provisioned
- Diagnostic settings to Log Analytics

### ❌ Gaps
- Event Hub routing/endpoint not wired in Terraform (API call required post-deploy)
- No private endpoint for Digital Twins or Event Hub
- No availability zone configuration

---

## Security

### ✅ Compliant
- System-assigned managed identity on Digital Twins
- Diagnostic settings (allLogs) to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- No private endpoint for Digital Twins instance
- Event Hub routing endpoint not wired — RBAC between DT and EH not defined
- No network restriction on Digital Twins (`public_network_access_enabled` default)
- No Key Vault for credential management

---

## Cost Optimization

### ✅ Compliant
- Digital Twins consumption-based pricing
- Standard Event Hub namespace (appropriate for IoT routing)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No Event Hub throughput unit scaling alert

---

## Operational Excellence

### ✅ Compliant
- PaaS IoT topology with system-assigned identity and centralized logging
- Diagnostic settings on Digital Twins
- All 6 CAF tags present

### ❌ Gaps
- Event Hub endpoint routing not wired — twin updates not routed to downstream consumers

---

## Performance Efficiency

### ✅ Compliant
- Event Hub for reliable high-throughput event ingestion
- System-assigned identity for fast credential-free access

### ❌ Gaps
- Event Hub routing not configured — no actual twin-to-event flow
- No throughput units configuration on Event Hub namespace

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Event Hub routing not wired | Add `azurerm_digital_twins_event_hub_endpoint` to wire DT instance to Event Hub; add RBAC `azurerm_role_assignment` (Azure Event Hubs Data Sender) |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for Digital Twins instance |
| Medium | No network restriction | Set `public_network_access_enabled = false` on Digital Twins once PE is added |
| Low | No throughput alert | Add `azurerm_monitor_metric_alert` for Event Hub incoming message rate |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~57% | Initial assessment. PaaS topology correct; Event Hub routing endpoint and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
