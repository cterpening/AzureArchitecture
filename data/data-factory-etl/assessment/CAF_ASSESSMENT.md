# CAF Assessment — Data Factory ETL

**Last assessed:** 2026-10-02
**Pattern:** `data/data-factory-etl/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/
**Origin:** azure-architecture-center

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 |
| Security | ⚠️ Partial | 3/5 |
| Cost Optimization | ❌ Gaps | 0/3 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ✅ Compliant | 4/5 |

**Overall:** ⚠️ Partial — 15/23 checks passed (~65%)

---

## Reliability

### ✅ Compliant
- End-to-end linked services with managed identity authentication
- Fine-grained RBAC scoped to raw, curated, and Key Vault resources
- Comprehensive ADF diagnostic categories forwarded to Log Analytics
- System-assigned managed identity on ADF

### ❌ Gaps
- No private endpoints — data plane for SQL and storage traverses public network

---

## Security

### ✅ Compliant
- Managed identity used for all linked service authentication
- RBAC scoped individually to raw/curated storage and Key Vault
- Comprehensive ADF diagnostic logging to Log Analytics Workspace

### ❌ Gaps
- SQL firewall rule `0.0.0.0/0` (`AllowAzureServices`) is too broad — allows all Azure tenant IPs
- No `azurerm_private_endpoint` for SQL, Storage, or Key Vault
- No ADF managed private endpoints for linked services

---

## Cost Optimization

### ✅ Compliant
- (None — cost controls absent)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — no spend alerting
- No activity-run cost monitoring or pipeline run alerts
- No guidance on integration runtime sizing for cost optimization

---

## Operational Excellence

### ✅ Compliant
- Comprehensive ADF diagnostic categories (pipelines, activities, triggers, integration runtimes)
- Fine-grained RBAC provides clear separation of data access responsibilities
- Managed identity eliminates credential rotation overhead
- CAF-consistent tags applied

### ❌ Gaps
- No alert rule for pipeline failures or long-running copy activities

---

## Performance Efficiency

### ✅ Compliant
- Managed identity eliminates authentication overhead on linked services
- RBAC role assignments enable optimized pass-through storage access
- Diagnostic telemetry supports pipeline performance analysis
- Raw/curated tier separation enables parallel ETL pipeline processing

### ❌ Gaps
- No private endpoints — SQL and storage latency impacted by public routing

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | SQL firewall `0.0.0.0` too broad | Replace `AllowAzureServices` rule with `azurerm_mssql_virtual_network_rule` or private endpoint |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` with 80/100% thresholds |
| Medium | No private endpoints | Add `azurerm_private_endpoint` for SQL, ADLS Gen2, and Key Vault |
| Medium | No ADF managed private endpoints | Add `azurerm_data_factory_managed_private_endpoint` for each linked service target |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~65% | Initial assessment. |
