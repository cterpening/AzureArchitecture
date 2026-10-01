# CAF Assessment — Azure Payment HSM

**Last assessed:** 2026-10-02
**Pattern:** `security/azure-payment-hsm/`
**Source:** https://learn.microsoft.com/en-us/azure/payment-hsm/overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- `azurerm_subnet.hsm` configured with the required `Microsoft.HardwareSecurityModules/dedicatedHSMs` delegation — correct HSM subnet provisioning
- ARM template deployment (`azurerm_resource_group_template_deployment.payment_hsm`) uses `payShield10K_LMK1_CPS60` SKU via `Incremental` mode with `depends_on` ensuring subnet pre-exists

### ❌ Gaps
- Single HSM instance (`stampId = "stamp1"`) with no secondary HSM — payment HSMs in production require HA pairs across two stamps
- No health probe or monitoring alert on the HSM; `azurerm_monitor_diagnostic_setting.main` references `azurerm_payment_hsm.main` which doesn't exist as a native Terraform resource (ARM-deployed only) — diagnostic wiring is broken
- `azurerm_log_analytics_workspace.main` references `azurerm_resource_group.main` but only `.this` is declared — broken reference

---

## Security

### ✅ Compliant
- `azurerm_subnet.hsm` with HSM delegation restricts subnet to dedicated HSM network interfaces only
- `azurerm_user_assigned_identity.main` defined for managed identity access
- `DataClassification = "Confidential"` tag applied to all resources

### ❌ Gaps
- No `azurerm_network_security_group` on `snet-payment-hsm` — the dedicated subnet has no NSG; HSM management traffic is unrestricted
- No private endpoint for management plane access — HSM management should be accessible only from designated management hosts
- ARM template does not configure HSM admin credentials or network profile with explicit management NIC — security configuration is incomplete for production

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` SKU

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- Payment HSM (`payShield10K_LMK1_CPS60`) costs ~$32,000+/month; no cost annotation, approval gate, or environment guard in the pattern
- Log Analytics retention is 30 days — insufficient for PCI DSS (12-month audit trail requirement); raises compliance risk and potential data re-ingestion costs

---

## Operational Excellence

### ✅ Compliant
- ARM template uses `Incremental` deployment mode with explicit `depends_on = [azurerm_subnet.hsm]`
- Consistent tag schema applied to all Terraform-managed resources
- `DataClassification = "Confidential"` tag correctly signals sensitivity

### ❌ Gaps
- Broken resource references (`azurerm_resource_group.main`, `azurerm_payment_hsm.main`) — multiple `.main` vs `.this` inconsistencies prevent successful `terraform validate`
- No outputs defined — HSM network profile ID, management host IP, and Log Analytics workspace ID should be exported
- ARM template embeds no rollback or failure handling strategy; Incremental mode may leave partial HSM configurations in place on error

---

## Performance Efficiency

### ✅ Compliant
- `payShield10K_LMK1_CPS60` supports 60 TPS — appropriate baseline for moderate payment workloads

### ❌ Gaps
- No guidance on selecting the correct payShield SKU for throughput (`CPS60` vs `CPS250` vs `CPS2500`) based on transaction volume
- Single stamp deployment — no throughput scaling across multiple HSM instances

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Broken resource references | Align all declarations and references to use `.this` or `.main` consistently | [ ] |
| High | Single HSM instance | Add second HSM in a separate stamp for HA; document HA pairing procedure | [ ] |
| High | No NSG on HSM subnet | Add `azurerm_network_security_group` allowing only management hosts on HSM ports | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| High | Log retention too short for PCI DSS | Raise `azurerm_log_analytics_workspace` retention to 365 days or use archive tier | [ ] |
| Medium | No outputs | Export HSM resource ID, management IP, and workspace ID as Terraform outputs | [ ] |
| Medium | Diagnostic setting broken | Fix `azurerm_monitor_diagnostic_setting.main` to target a valid resource ID (ARM-deployed HSM has no native Terraform ID) | [ ] |
| Low | No throughput sizing guidance | Add README documenting SKU selection (CPS60/250/2500) based on TPS requirements | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure Payment HSM is a highly regulated, extremely high-cost service. It should never be deployed to dev/test without explicit approval; the pattern's default `environment = "dev"` is inappropriate.
- The `azurerm_payment_hsm` native resource does not exist in azurerm `~> 3.x`; ARM template deployment is the correct approach, but it means the diagnostic setting cannot reference the HSM as a Terraform-typed resource. Azure Monitor metrics for the HSM must be configured via the Azure Portal or ARM directly.
- PCI DSS compliance requires HSM key ceremony documentation, dual control, and split knowledge procedures that are outside Terraform scope but must be referenced in accompanying runbooks.
