# CAF Assessment — Azure Attestation

**Last assessed:** 2026-10-02
**Pattern:** `security/azure-attestation/`
**Source:** https://learn.microsoft.com/en-us/azure/attestation/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 12/24 total checks passed (~50%)

---

## Reliability

### ✅ Compliant
- `azurerm_attestation_provider.this` deployed with environment-qualified name (`attest${var.environment}`)
- Tags include `Environment`, `Owner`, `CostCenter`, `DataClassification` — supports operational triage

### ❌ Gaps
- No multi-region or zone-redundant attestation provider — single `eastus2` instance is a SPOF for attestation workloads
- No health alert or `azurerm_monitor_metric_alert` on `azurerm_attestation_provider.this` for availability
- `azurerm_log_analytics_workspace.main` references `azurerm_resource_group.main` but only `azurerm_resource_group.this` is declared — broken reference (name inconsistency between `this` and `main`)

---

## Security

### ✅ Compliant
- `azurerm_user_assigned_identity.main` defined — managed identity pattern in place
- `azurerm_monitor_diagnostic_setting.main` enabled with `allLogs` + `AllMetrics` sent to Log Analytics
- `DataClassification = "confidential"` tag applied to all resources

### ❌ Gaps
- No `azurerm_key_vault` — attestation policy signing keys should be stored in Key Vault; no CMK for policy signing
- No network access restriction on `azurerm_attestation_provider.this` — provider accepts requests from any network; no `network_acls` block
- No private endpoint for `azurerm_attestation_provider.this` — attestation URIs are publicly reachable

---

## Cost Optimization

### ✅ Compliant
- `azurerm_log_analytics_workspace.main` uses `PerGB2018` SKU (pay-per-use) with 30-day retention

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- No lifecycle management or data export configured on the Log Analytics workspace to manage long-term log costs
- Dedicated attestation provider cost not estimated; no cost tagging per attestation use-case

---

## Operational Excellence

### ✅ Compliant
- `azurerm_monitor_diagnostic_setting.main` captures `allLogs` and `AllMetrics` for the attestation provider
- Consistent tag schema (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`) on all resources
- `output "attestation_uri"` exported for downstream consumers
- Terraform provider version pinned to `~> 3.0`

### ❌ Gaps
- Broken resource references (`azurerm_resource_group.main` vs `azurerm_resource_group.this`) — the file would fail `terraform validate`; requires consolidation to a single naming convention

---

## Performance Efficiency

### ✅ Compliant
- Attestation provider is a managed, serverless service — no sizing decisions required
- Log Analytics `PerGB2018` scales automatically with ingestion volume

### ❌ Gaps
- No consideration of attestation request throttling limits; no scaling guidance documented
- Single region (`eastus2`) only — no geo-load-balancing or Traffic Manager for multi-region attestation latency reduction

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken `azurerm_resource_group.main` references | Rename all `.main` references to `.this` (or vice-versa) throughout main.tf | [ ] |
| High | No network restriction on attestation provider | Add `network_acls` block or private endpoint to `azurerm_attestation_provider.this` | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No Key Vault for policy signing keys | Add `azurerm_key_vault` (Premium SKU) and store attestation signing keys | [ ] |
| Medium | No private endpoint | Add `azurerm_private_endpoint` for attestation provider | [ ] |
| Medium | No availability alert | Add `azurerm_monitor_metric_alert` on attestation provider health | [ ] |
| Low | No multi-region deployment | Document or add secondary attestation provider in paired region | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~50% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `azurerm_attestation_provider` does not support `network_acls` in azurerm `~> 3.x`; network isolation must be achieved via private endpoints and DNS override.
- The broken reference (`azurerm_resource_group.main` vs `.this`) is a pre-existing bug in main.tf that will cause `terraform apply` to fail; it must be fixed before any other remediation can be applied.
- Log Analytics retention is set to 30 days — for security workloads consider raising to ≥90 days per Microsoft Sentinel recommendations.
