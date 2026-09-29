# CAF Assessment — Azure Synapse Analytics End-to-End

**Last assessed:** 2026-09-29
**Pattern:** `data/synapse-analytics-end-to-end/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/example-scenario/dataplate2e/data-platform-end-to-end
**Origin:** azure-architecture-center

> **Assessment correction note:** An earlier assessment (2026-09-29) was written against the wrong path (`data/azure-synapse-analytics-e2e/` — empty stub). This is the correct assessment against the real IaC at `data/synapse-analytics-end-to-end/`.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (all flags on) |
|---|---|---|
| Reliability | ⚠️ Partial 4/8 | ✅ 6/8 |
| Security | ⚠️ Partial 6/8 | ✅ 8/8 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 7/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/6 | ✅ 6/6 |

**Sandbox score:** ~74% — solid for a reference pattern
**Production score (flags enabled):** ~90% — near-full compliance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_private_endpoints` | `false` | Sets `public_network_access_enabled = false`; removes `AllowAzureServices` firewall rule | Breaks standalone sandbox — no VNet required when off |
| `enable_data_exfiltration_protection` | `false` | Sets `data_exfiltration_protection_enabled = true` on the workspace | **Irreversible once set** — cannot be disabled after deployment |
| `enable_budget_alert` | `false` | Creates 80%/100% budget alerts on the resource group | Requires `budget_contact_email` input |
| `storage_replication` | `"LRS"` | Change to `"GRS"` or `"GZRS"` for geo-redundant ADLS | Cost — GRS is 2× the price of LRS |
| `enable_dedicated_sql_pool` | `false` | Deploys a dedicated SQL pool at chosen DWU | Very high cost — DW100c ~$864/month |

---

## Reliability

### ✅ Compliant
- User-assigned managed identity on Synapse workspace
- Managed virtual network enabled (workspace-level isolation)
- Auto-pause on Spark pool (15 minutes) prevents runaway cost and enables restart
- Spark pool autoscale (3–10 nodes)
- Dedicated SQL pool optional (not deployed by default — cost-gated)

### ❌ Gaps
- ADLS Gen2 uses LRS by default — no geo-redundancy (`storage_replication = "LRS"`) — **change to GRS for production**
- No backup strategy documented for dedicated SQL pool restore points
- No availability zone configuration on storage account

---

## Security

### ✅ Compliant
- User-assigned managed identity with Storage Blob Data Contributor + Key Vault Secrets User RBAC
- Key Vault with RBAC, soft delete, purge protection
- Managed virtual network enabled (traffic stays within Synapse managed network)
- All 6 mandatory CAF tags with defaults (`DataClassification = "Confidential"`)
- Comprehensive diagnostic settings (SynapseRbacOperations, GatewayApiRequests, BuiltinSqlReqsEnded)
- TLS 1.2 minimum on ADLS
- Public blob access disabled on ADLS

### ❌ Gaps
- `AllowAzureServices` firewall rule open by default — **set `enable_private_endpoints = true` for production**
- Data exfiltration protection off by default — **set `enable_data_exfiltration_protection = true` for regulated workloads** (note: irreversible)

---

## Cost Optimization

### ✅ Compliant
- Dedicated SQL pool off by default (`enable_dedicated_sql_pool = false`)
- Spark pool auto-pause (15 min) — significant cost saving
- Spark pool autoscale (3–10 nodes)
- Serverless SQL pool always available (pay per query, no base cost)
- Log Analytics retention configurable

### ❌ Gaps
- No budget alert by default — **set `enable_budget_alert = true` for production** (Synapse costs can spike)
- No storage lifecycle policy on ADLS raw/curated zones
- GRS storage cost implication not documented

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Synapse workspace
- Log Analytics workspace
- All 6 CAF tags with meaningful defaults
- Variable descriptions explain all trade-offs inline (including the irreversible exfiltration flag)
- README and ARCHITECTURE.md present

---

## Performance Efficiency

### ✅ Compliant
- Spark pool with Memory Optimized nodes for data processing
- Serverless SQL pool for ad-hoc queries (no pre-provisioning)
- ADLS hierarchical namespace (optimised for analytics workloads)
- Spark autoscale 3–10 nodes handles variable load

### ❌ Gaps
- Spark Small node size may be under-provisioned for large datasets — document sizing guidance

---

## Remediation Plan

| Priority | Gap | Fix | Flag |
|---|---|---|---|
| High | `AllowAzureServices` open | Set `enable_private_endpoints = true` | `enable_private_endpoints` |
| High | No budget alert | Set `enable_budget_alert = true`; set `budget_contact_email` | `enable_budget_alert` |
| High | LRS storage | Set `storage_replication = "GRS"` for production | `storage_replication` |
| Medium | No exfiltration protection | Set `enable_data_exfiltration_protection = true` — **plan carefully, irreversible** | `enable_data_exfiltration_protection` |
| Low | Spark node sizing | Add Spark sizing guidance table to README | Docs only |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | 74% / 90% | Initial assessment against `data/synapse-analytics-end-to-end/`. Added `enable_private_endpoints`, `enable_data_exfiltration_protection`, `enable_budget_alert` feature flags to IaC. |

_Next revision (Rev B) due when a flag is promoted to default=true, a new gap is found, or at the next scheduled CAF review._
