# CAF Assessment — Zero Trust Network with Azure Firewall Premium

**Last assessed:** 2026-09-29
**Pattern:** `security/zero-trust-network-firewall/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 5/8 |
| Security | ✅ Compliant | 8/8 |
| Cost Optimization | ⚠️ Partial | 3/7 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 26/36 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- Azure Firewall Premium (stateful, zone-aware SKU)
- Application Gateway with WAF v2
- Key Vault for certificate management
- Diagnostic settings on all network resources
- NSGs on all subnets

### ❌ Gaps
- No availability zones on Application Gateway or Firewall
- No active-active Firewall configuration
- No health probe customization on Application Gateway
- No geo-redundancy — single region deployment

---

## Security

### ✅ Compliant
- Azure Firewall Premium with IDPS enabled
- Application Gateway WAF v2 in Prevention mode
- RBAC role assignments configured
- Key Vault for TLS certificate storage
- Managed identity on Application Gateway (for Key Vault cert access)
- Diagnostic settings comprehensive (Firewall logs, WAF logs, flow logs)
- All 6 mandatory CAF tags with defaults including `DataClassification`
- TLS 1.2 minimum enforced
- Private IP on Firewall / internal routing

---

## Cost Optimization

### ✅ Compliant
- Firewall Premium SKU justified by IDPS requirement
- Application Gateway v2 autoscales (min/max capacity variable)

### ❌ Gaps
- No budget alert (Firewall Premium ~$2.50/hour + data processing)
- Application Gateway minimum capacity of 2 — document cost vs 0
- No Firewall Policy rule consolidation guidance

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings on Firewall (all categories), Application Gateway, WAF, NSG flow logs
- Log Analytics workspace
- All 6 CAF tags present
- README and ARCHITECTURE.md with Zero Trust principles
- Firewall Policy with rule collection groups

### ❌ Gaps
- No alert rule for WAF rule triggers or Firewall threat intelligence hits

---

## Performance Efficiency

### ✅ Compliant
- Application Gateway v2 with autoscale
- Azure Firewall Premium handles up to 30 Gbps
- Connection draining configured

### ❌ Gaps
- No Application Gateway autoscale policy tuning documentation
- No Firewall policy rule optimization (DNAT vs Network vs Application priority)
- No latency baseline documented

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — Premium Firewall is expensive |
| High | No WAF alert | Add `azurerm_monitor_metric_alert` for WAF blocked requests |
| Medium | No AZ configuration | Add `zones = ["1","2","3"]` to Firewall and Application Gateway |
| Medium | No threat intel alert | Add Log Analytics alert query for Firewall threat intelligence hits |
| Low | Rule optimization docs | Add Firewall policy best practices section to ARCHITECTURE.md |


---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-09-29 | IBM Bob | ~72% | Initial assessment. No IaC changes — gaps documented in remediation plan. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
