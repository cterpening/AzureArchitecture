# CAF Assessment — Connected Factory IIoT

**Last assessed:** 2026-10-02
**Pattern:** `industry/connected-factory-iiot/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/industries/manufacturing/extract-transform-load-debatch-structured-data

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 4/5 | ✅ 5/5 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ⚠️ Partial 4/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~58% — strong storage hardening and IoT routing; missing diagnostics on DT/Storage and no KV reduce score
**Production score (hardening applied):** ~87% — strong compliance after DT/Storage diagnostics, KV, and private endpoints

---

## Reliability

### ✅ Compliant
- IoT Hub message routing to Storage end-to-end — complete IIoT ingestion pipeline
- `SystemAssigned` MI on three resources — secure credential-free operations across services
- `allow_nested_items_to_be_public=false` — storage data not publicly exposed
- TLS 1.2 on storage — encrypted data access

### ❌ Gaps
- No private endpoints — IIoT data from factory floor traverses public internet. **Add private endpoints for IoT Hub and storage.**

---

## Security

### ✅ Compliant
- `SystemAssigned` MI on three resources — no stored credentials
- `allow_nested_items_to_be_public=false` + TLS 1.2 — storage hardened
- IoT Hub message routing — data flow controlled and auditable

### ❌ Gaps
- Storage connection string in IoT Hub endpoint — credential exposed in Terraform state. **Replace storage connection string with MI-based routing using `azurerm_iothub_endpoint_storage_container` with `authentication_type="identityBased"`.**
- No Key Vault — connection strings and secrets stored outside KV. **Add KV for secrets management.**
- No diagnostic settings for Digital Twins or Storage — only partial observability. **Add `azurerm_monitor_diagnostic_setting` for both.**
- No private endpoints. **Add private endpoints for IoT Hub + storage.**

---

## Cost Optimization

### ✅ Compliant
- `SystemAssigned` MI on three resources — no extra identity object costs
- TLS 1.2 — no encryption-fallback overhead
- IoT Hub message routing — direct-to-storage reduces processing cost vs intermediary services

### ❌ Gaps
- No budget alert — IoT Hub + Digital Twins message volume drives costs. **Add `azurerm_consumption_budget_resource_group`.**
- No IoT Hub tier/unit parameterisation guidance. **Document IoT Hub tier right-sizing in ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- End-to-end IoT pipeline (IoT Hub → routing → Storage) — complete observable pipeline
- `SystemAssigned` MI on three resources — consistent identity model
- Storage hardened with TLS + no public blob — operational security baseline

### ❌ Gaps
- No diagnostic settings for Digital Twins or Storage — two of three pipeline components unmonitored. **Add diagnostic settings for DT + Storage.**
- Storage connection string in IoT Hub endpoint — operational credential rotation burden. **Switch to identity-based routing.**

---

## Performance Efficiency

### ✅ Compliant
- Direct IoT Hub → Storage routing — minimal latency in the hot path
- TLS 1.2 — minimal performance overhead
- `SystemAssigned` MI — low-latency credential resolution

### ❌ Gaps
- No IoT Hub partitioning or throughput tuning documented. **Document partition count and throughput unit selection for high-volume IIoT scenarios.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No DT + Storage diagnostic settings | Add `azurerm_monitor_diagnostic_setting` for Digital Twins and Storage | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Connection string in IoT Hub endpoint | Replace with MI-based identity routing (`authentication_type="identityBased"`) | [ ] |
| Medium | Add KV for connection strings | Add `azurerm_key_vault` and store all secrets in KV | [ ] |
| Medium | No private endpoints | Add private endpoints for IoT Hub + storage | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / ~87% | Initial full 5-pillar assessment. Missing DT/Storage diagnostics, storage connection string in endpoint, and budget alert identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
