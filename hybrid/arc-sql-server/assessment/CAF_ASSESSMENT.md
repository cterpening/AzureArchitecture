# CAF Assessment — Arc SQL Server (Stub)

**Last assessed:** 2026-10-02
**Pattern:** `hybrid/arc-sql-server/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-arc/data/managed-instance-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ❌ 1/6 | ⚠️ Partial 4/6 |
| Security | ❌ 1/6 | ⚠️ Partial 4/6 |
| Cost Optimization | ❌ 1/4 | ⚠️ Partial 3/4 |
| Operational Excellence | ❌ 1/5 | ⚠️ Partial 4/5 |
| Performance Efficiency | ❌ 1/4 | ⚠️ Partial 3/4 |

**Sandbox score:** ~25% — near-empty stub; Arc machine and SQL Server extension absent; not deployable
**Production score (hardening applied):** ~72% — viable after full Arc machine + SQL extension + LAW implementation

---

## Reliability

### ✅ Compliant
- User-Assigned Identity (UAI) provisioned — service identity foundation
- `required_version` set — provider version pinned
- Diagnostic intent present in code — observability pattern acknowledged

### ❌ Gaps
- **Critical:** `azurerm_arc_machine` data source not declared — on-premises server cannot be represented in Azure. **Add `azurerm_arc_machine` (data source for pre-existing Arc machine) to reference the onboarded server.**
- **Critical:** No `azurerm_arc_machine_extension` for SQL Server — the SQL Server Arc extension is absent. **Add SQL Server Arc extension resource.**
- Undefined local symbols — all resources referencing locals will fail at `terraform plan`. **Define all referenced locals.**
- No variables or outputs defined. **Add `variables.tf` and `outputs.tf`.**

---

## Security

### ✅ Compliant
- UAI provisioned — managed identity foundation
- `required_version` set — reproducible provider pin

### ❌ Gaps
- **Critical:** No Arc machine or SQL extension — no security configuration can be applied to a non-existent resource. **Implement Arc machine data source + SQL extension.**
- No LAW or diagnostic settings — security audit logging absent. **Add LAW + diagnostic settings targeting Arc machine extension.**
- No Defender for SQL ARM template wired. **Add Defender for SQL via ARM template for advanced threat detection.**
- Undefined locals prevent deployment. **Define all symbols.**

---

## Cost Optimization

### ✅ Compliant
- UAI provisioned — single identity avoids duplicate costs

### ❌ Gaps
- **Critical:** Non-functional stub — $0 cost but also no value. **Implement complete pattern.**
- No budget alert — Arc SQL Server is licensed per core under Hybrid Benefit. **Add `azurerm_consumption_budget_resource_group`.**
- No license type parameterisation (`BasePrice` vs `LicenseIncluded`). **Add `license_type` variable to control Hybrid Benefit usage.**

---

## Operational Excellence

### ✅ Compliant
- UAI provisioned — operational identity model
- `required_version` set — reproducible deployments

### ❌ Gaps
- **Critical:** Near-empty stub — Arc machine, SQL extension, LAW, diagnostics all absent. **Implement complete pattern.**
- Undefined local symbols — will break plan. **Define all locals.**
- No variables or outputs. **Add `variables.tf` and `outputs.tf`.**
- No Defender for SQL integration. **Wire Defender for SQL via ARM template.**

---

## Performance Efficiency

### ✅ Compliant
- UAI provisioned — low-latency identity resolution

### ❌ Gaps
- **Critical:** No Arc machine or SQL extension — no performance characteristics to evaluate. **Implement Arc SQL Server pattern.**
- No performance tier guidance for Arc SQL Server. **Document expected CPU/memory resource allocation per Arc SQL instance in ARCHITECTURE.md.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | No Arc machine data source | Add `azurerm_arc_machine` data source referencing pre-existing Arc-onboarded server | [ ] |
| Critical | No SQL Server Arc extension | Add `azurerm_arc_machine_extension` for SQL Server Arc extension | [ ] |
| High | No LAW + diagnostic settings | Add Log Analytics workspace and diagnostic settings | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No Defender for SQL | Wire Defender for SQL advanced threat detection via ARM template | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~25% / ~72% | Initial full 5-pillar assessment. Pattern identified as near-empty stub requiring full Arc machine + SQL extension implementation. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- `azurerm_arc_machine` is a data source (not a resource) in the AzureRM provider — the server must already be onboarded to Azure Arc via the Arc agent before Terraform can reference it.
- The SQL Server Arc extension (`WindowsAgent.SqlServer` or `LinuxAgent.SqlServer`) is deployed via `azurerm_arc_machine_extension` — this installs the extension on the Arc-onboarded server and registers it with Azure for monitoring and licensing.
- Defender for SQL for Arc-enabled servers requires a separate ARM template deployment or Azure Policy assignment — it cannot be configured via the Terraform AzureRM provider directly at this time.
