# CAF Assessment — SQL Auto-Failover Group

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/sql-auto-failover/`
**Source:** https://learn.microsoft.com/en-us/azure/azure-sql/database/auto-failover-group-overview

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ✅ 5/6 | ✅ 6/6 |
| Security | ⚠️ Partial 3/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 5/5 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~65% — solid failover configuration undermined by hardcoded password and no private endpoints
**Production score (hardening applied):** ~89% — strong compliance after credential management and private endpoint fixes

---

## Reliability

### ✅ Compliant
- Automatic failover group with 60-minute grace period — controlled failover avoids split-brain
- `SystemAssigned` MI on both primary and secondary SQL servers — credential-free operations
- Multi-resource diagnostics (server + database levels) — comprehensive observability during failover
- 90-day Log Analytics workspace retention — adequate audit history for failover root-cause analysis
- TLS 1.2 minimum on both servers — encrypted replication channel

### ❌ Gaps
- No failover listener private DNS — applications connecting via failover listener endpoint require DNS resolution that may not work in private network scenarios. **Add private DNS zone for the failover group listener.**

---

## Security

### ✅ Compliant
- TLS 1.2 minimum enforced on both primary and secondary servers
- `SystemAssigned` MI on both servers — no stored credentials for server-level operations
- Multi-resource diagnostic settings — security event capture on both servers and database

### ❌ Gaps
- **Critical:** Hardcoded `sql_admin_password` default — credential exposed in state file and version control. **Replace with `random_password` resource + `azurerm_key_vault_secret` storage.**
- No private endpoint for either SQL server — all traffic including replication is public. **Add `azurerm_private_endpoint` for both primary and secondary SQL servers.**
- No TDE with Customer-Managed Key (CMK) — data at rest uses service-managed keys only. **Add `azurerm_mssql_server_transparent_data_encryption` with CMK via Key Vault.**

---

## Cost Optimization

### ✅ Compliant
- Automatic failover group avoids manual intervention costs during outages
- 90-day LAW retention is proportionate for SQL audit requirements
- `SystemAssigned` MI avoids extra identity management overhead

### ❌ Gaps
- No budget alert — dual-server geo-replication costs are significant. **Add `azurerm_consumption_budget_resource_group`.**
- No DTU/vCore right-sizing guidance. **Document recommended SKU for dev/prod in variables.tf or ARCHITECTURE.md.**

---

## Operational Excellence

### ✅ Compliant
- Automatic failover group with configurable grace period — self-healing DR
- Multi-resource diagnostics on all four components (primary server, secondary server, primary DB, secondary DB)
- 90-day LAW retention — adequate operational history
- `SystemAssigned` MI on both servers — consistent identity model

### ❌ Gaps
- No failover test runbook — automatic failover groups should be tested quarterly. **Document test procedure in ARCHITECTURE.md.**
- No post-failover re-protection guidance (reseeding the old primary as the new secondary). **Add operational runbook section.**

---

## Performance Efficiency

### ✅ Compliant
- Automatic failover group provides low-RTO recovery without manual steps
- TLS 1.2 on replication channel — minimal performance overhead vs TLS 1.0/1.1
- Multi-resource diagnostics — performance baseline captured for both servers
- `SystemAssigned` MI — low-latency credential resolution

### ❌ Gaps
- No read-scale secondary configuration — secondary server not used for read workloads during normal operations. **Evaluate `read_write_endpoint_failover_policy` and read-only endpoint for reporting workloads.**

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| Critical | Hardcoded SQL admin password | Replace default password with `random_password` resource + `azurerm_key_vault_secret` | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No private endpoints for SQL servers | Add `azurerm_private_endpoint` for both primary and secondary SQL servers | [ ] |
| Low | No TDE with CMK | Add `azurerm_mssql_server_transparent_data_encryption` with CMK via Key Vault | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~65% / ~89% | Initial full 5-pillar assessment. Hardcoded password, private endpoints, and TDE/CMK gaps identified. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The hardcoded `sql_admin_password` default is the most critical security gap — it will appear in `terraform.tfstate` in plaintext and may be committed to version control. Replace with `random_password` + Key Vault before any production deployment.
- Automatic failover groups have two endpoints: read-write (always points to primary) and read-only (points to secondary). Wiring reporting applications to the read-only endpoint reduces primary server load during normal operations.
- Private DNS zone for the failover group listener (`<name>.database.windows.net`) must be created in both the primary and DR VNets for applications to resolve the failover listener after DR events.
