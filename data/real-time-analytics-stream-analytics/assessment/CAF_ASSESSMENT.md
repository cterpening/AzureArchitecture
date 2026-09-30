# CAF Assessment — Real-Time Analytics with Stream Analytics

**Last assessed:** 2026-09-30
**Pattern:** `data/real-time-analytics-stream-analytics/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/data/stream-processing-stream-analytics

> **Assessment refresh note:** The previous assessment (Rev A, 2026-05-08) was grounded in the correct pattern but lacked sandbox/production score split and used the old format. This revision re-scores against the actual Terraform.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/5 | ✅ 5/5 |

**Sandbox score:** ~68% — solid streaming foundation, monitoring and SQL security gaps
**Production score (flags enabled):** ~86% — near-full compliance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_diagnostics` | `false` | Log Analytics workspace + App Insights — all monitoring conditional on this | Saves cost in dev/test |
| `enable_alerts` | `false` | Watermark delay, runtime error, SU utilization, throttling alerts | Requires email addresses configured |
| `alert_email_addresses` | `[]` | Alert action group email targets | No default recipients |
| `enable_sql_output` | (parameterised) | Stream Analytics SQL output | Optional output target |
| `enable_storage_output` | (parameterised) | Stream Analytics ADLS Gen2 output | Optional output target |

---

## Reliability

### ✅ Compliant
- Event Hubs auto-inflate enabled (2–10 throughput units) — absorbs burst ingestion
- Stream Analytics streaming units configurable (1–192)
- SQL Database zone-redundant option available via variable
- Log Analytics + Application Insights when `enable_diagnostics = true`
- Metric alerts for watermark delay, SU utilization, output failures, runtime errors

### ❌ Gaps
- `enable_diagnostics` defaults to `false` — Log Analytics not deployed by default. **Set `enable_diagnostics = true` for any non-trivial deployment.**
- No geo-replication or failover for Stream Analytics — single-region only. For production DR, a secondary job in another region is needed.
- SQL backup retention uses platform default (7-day PITR). **Increase to 35 days via `azurerm_mssql_database` `short_term_retention_policy`.**

---

## Security

### ✅ Compliant
- Stream Analytics uses system-assigned managed identity
- Key Vault deployed for secret storage
- All 6 CAF tags present (`DataClassification = "Confidential"`) in `locals.tf`
- TLS 1.2 enforced on storage and SQL

### ❌ Gaps
- No SQL Server auditing (`azurerm_mssql_server_extended_auditing_policy`) — no data-plane access trail. **Critical for any production SQL output.**
- SQL firewall rule uses `0.0.0.0/0.0.0.0` (AllowAzureServices) — overly broad. **Restrict to Stream Analytics managed IP range or use private endpoint.**
- No `azurerm_monitor_diagnostic_setting` on Event Hubs or SQL by default (only conditionally via `enable_diagnostics`). **Make at least Event Hubs diagnostics unconditional.**
- SQL credentials in connection string rather than managed identity authentication. **Use MSI-based SQL auth for Stream Analytics outputs.**

---

## Cost Optimization

### ✅ Compliant
- Stream Analytics SUs configurable — can start at 1 and scale
- Event Hubs auto-inflate avoids over-provisioning
- `PerGB2018` Log Analytics SKU — pay-per-use when enabled
- SQL Database SKU parameterised (Basic/Standard/Premium)

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- No storage lifecycle policy for archived events. **Add `azurerm_storage_management_policy` to tier raw events to Cool after 30 days.**
- `enable_diagnostics = false` by default means monitoring cost is invisible until enabled — document expected Log Analytics cost in README.

---

## Operational Excellence

### ✅ Compliant
- Full Terraform IaC across 11 `.tf` files (event-hubs, stream-analytics, sql-database, storage, key-vault, monitoring, locals, variables, outputs, resource-group, main)
- Rich alert ruleset in `monitoring.tf` — watermark delay, runtime errors, SU utilization, output failures, Event Hubs throttling
- Action group with dynamic email receivers
- All 6 CAF tags in `locals.tf`
- `random_string` suffix on resource names

### ❌ Gaps
- All monitoring is conditional on `enable_diagnostics = true` — a new deployer gets no observability by default. **Change `enable_diagnostics` default to `true`.**

---

## Performance Efficiency

### ✅ Compliant
- Event Hubs with 4–32 partitions — horizontal scale for high-throughput ingestion
- Stream Analytics tumbling/hopping window queries — correct for aggregation use case
- SQL output with batch settings — avoids per-row insert overhead
- Storage output with ADLS Gen2 — hierarchical namespace for analytics-optimised reads
- SU autoscaling variable — caller can right-size

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | `enable_diagnostics` defaults false | Change default to `true` in `variables.tf` | [ ] |
| High | No SQL Server auditing | Add `azurerm_mssql_server_extended_auditing_policy` to `sql-database.tf` | [ ] |
| High | SQL firewall too permissive | Restrict to Stream Analytics subnet or managed IP | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | SQL backup retention 7 days | Add `short_term_retention_policy { retention_days = 35 }` | [ ] |
| Medium | No managed identity SQL auth | Configure Stream Analytics output to use MSI | [ ] |
| Low | No storage lifecycle policy | Add `azurerm_storage_management_policy` for Cool tiering | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~68% / — | Migrated from CAF_ASSESSMENTS/REAL_TIME_ANALYTICS_ASSESSMENT. Original Phase 5 audit. |
| B | 2026-09-30 | IBM Bob | ~68% / ~86% | Full 5-pillar refresh. Added sandbox/prod split. Identified `enable_diagnostics` default, SQL auditing, and budget alert gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The monitoring infrastructure in this pattern is the best-designed in the repo for alert coverage — watermark delay, SU utilization, throttling, and output failures are all covered. The only issue is it's gated behind `enable_diagnostics = false` by default.
- Stream Analytics does not support private endpoints in all regions — check regional availability before mandating network isolation.
