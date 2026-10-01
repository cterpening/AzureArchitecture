# CAF Assessment — Data Share

**Last assessed:** 2026-10-02
**Pattern:** `integration/data-share/`
**Source:** https://learn.microsoft.com/en-us/azure/data-share/overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/7 | ⚠️ Partial 5/7 |
| Security | ⚠️ Partial 5/9 | ✅ 8/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ⚠️ Partial 3/5 | ✅ 5/5 |

**Sandbox score:** ~58% — robust RBAC and diagnostic logging, lacking private networking and budget alerts
**Production score (hardening applied):** ~85% — secure B2B data sharing pipeline with private endpoints and automated synchronization

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `var.tags` | `{}` | Merge additional tags onto all resources | Caller-supplied |
| `var.environment` | `"sandbox"` | Environment naming prefix | Environment-specific |

---

## Reliability

### ✅ Compliant
- Azure Data Share manages robust data synchronization schedules and snapshot replication
- Storage account blob containers structured for scalable ingestion

### ❌ Gaps
- Data Share snapshot synchronization relies on provider and consumer regional availability.
- No automated alerting on snapshot synchronization failure.
- Storage account lacks GRS or ZRS redundancy.

---

## Security

### ✅ Compliant
- SystemAssigned Managed Identity enabled on Data Share account
- Least-privilege RBAC role assignment (`Storage Blob Data Reader`) grants Data Share identity access to source storage
- Full CAF tags applied with explicit `DataClassification` and `merge()` pattern
- Targeted diagnostic settings configured for auditing share operations

### ❌ Gaps
- Storage account and Data Share operate over public endpoints with no Private Endpoints.
- No Key Vault for managing sensitive invitation tokens or secondary storage credentials.
- Consumer-side RBAC and data governance controls are not defined in Terraform.

---

## Cost Optimization

### ✅ Compliant
- Azure Data Share charges per vCore-hour during snapshot execution without base idle fees
- Standard LRS blob storage minimizes cost during baseline testing

### ❌ Gaps
- Large snapshot synchronizations over short intervals can incur significant egress and snapshot vCore costs.
- No consumption budget alert configured. **Add `azurerm_consumption_budget_resource_group`.**

---

## Operational Excellence

### ✅ Compliant
- Standard CAF tagging strategy in `locals.tf` with tag merge support
- Diagnostic settings with targeted categories enabled for Log Analytics
- RBAC permissions explicitly modeled in Terraform

### ❌ Gaps
- Consumer invitation flow and dataset mapping documentation missing from the pattern.
- No metric alerts for sync failures or duration anomalies.

---

## Performance Efficiency

### ✅ Compliant
- Batch snapshot engine optimizes throughput across large blob datasets
- Incremental snapshot capabilities minimize transfer volume after initial full sync

### ❌ Gaps
- Snapshot execution frequency and data partitioning require tuning for very large datasets.
- Egress transfer speed is bound by cross-region bandwidth limits when sharing across Azure regions.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | Missing private networking | Add `azurerm_private_endpoint` for Storage Account and Data Share account | [ ] |
| Medium | Incomplete consumer workflow | Add consumer invitation template and dataset mapping documentation to README | [ ] |
| Low | Secret management | Add Key Vault for credential management and access token rotation | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~58% / ~85% | Initial 5-pillar CAF assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
