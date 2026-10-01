# CAF Assessment — Azure Digital Twins (Industry)

**Last assessed:** 2026-10-02
**Pattern:** `industry/azure-digital-twins/`
**Source:** https://learn.microsoft.com/en-us/azure/digital-twins/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 4/5 | ✅ 5/5 |
| Security | ⚠️ Partial 3/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 4/5 | ✅ 5/5 |
| Performance Efficiency | ✅ 3/4 | ✅ 4/4 |

**Sandbox score:** ~58% — strong dual-diagnostic and IoT integration; private endpoint and budget gaps reduce score
**Production score (hardening applied):** ~87% — strong compliance after private endpoints and Event Hub retention variable

---

## Reliability

### ✅ Compliant
- Dual diagnostic settings (Digital Twins + IoT Hub with targeted categories) — layered observability
- `SystemAssigned` MI — secure credential-free operations
- IoT Hub + Event Hubs provisioned — complete IoT ingestion pipeline

### ❌ Gaps
- `event_hub_retention_in_days=1` hardcoded — 1-day retention insufficient for replay/debug scenarios. **Make `message_retention` a variable with default 7 days.**

---

## Security

### ✅ Compliant
- `SystemAssigned` MI on Digital Twins instance
- Targeted diagnostic categories for both DT and IoT Hub
- Event Hubs provisioned in same tenant — data does not leave trust boundary

### ❌ Gaps
- No private endpoint on Digital Twins or IoT Hub — PHI/PII data traverses public endpoints. **Add `azurerm_private_endpoint` for both DT instance and IoT Hub.**
- No Key Vault — connection strings/secrets stored outside KV. **Add KV for connection string storage and secrets management.**
- No CMK encryption on Digital Twins. **Evaluate CMK for data-at-rest encryption.**

---

## Cost Optimization

### ✅ Compliant
- Shared LAW for both DT and IoT Hub diagnostics — no duplicate workspace cost
- `SystemAssigned` MI — no extra identity object costs

### ❌ Gaps
- No budget alert — Digital Twins + IoT Hub + Event Hubs combined costs can grow with message volume. **Add `azurerm_consumption_budget_resource_group`.**
- `event_hub_retention_in_days=1` hardcoded — parameterise to allow cost-right-sizing per environment. **Make variable with default 7.**

---

## Operational Excellence

### ✅ Compliant
- Dual diagnostic settings with targeted categories — rich operational telemetry
- IoT Hub + Event Hubs + DT form complete pipeline — end-to-end data flow deployable
- `SystemAssigned` MI — clean identity model

### ❌ Gaps
- Hardcoded `message_retention=1` — operational recovery window too short. **Parameterise Event Hub retention.**

---

## Performance Efficiency

### ✅ Compliant
- Event Hubs as buffer between IoT Hub and DT — decouples ingestion from processing
- Targeted diagnostic categories — avoids LAW ingestion overhead from unnecessary log categories
- `SystemAssigned` MI — low-latency credential resolution

### ❌ Gaps
- No Event Hub partition count configuration — default partitioning may bottleneck high-throughput IoT scenarios. **Parameterise `partition_count` for Event Hub.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for Digital Twins instance and IoT Hub | [ ] |
| Medium | Hardcoded Event Hub retention | Make `message_retention` a variable with default 7 days | [ ] |
| Low | No Key Vault | Add KV for connection string and secret storage | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / ~87% | Initial full 5-pillar assessment. Budget alert, private endpoints, and Event Hub retention gaps identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
