# CAF Assessment — Azure DDoS IP Protection

**Last assessed:** 2026-10-02
**Pattern:** `security/azure-ddos-ip-protection/`
**Source:** https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 checks |
| Security | ⚠️ Partial | 4/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ⚠️ Partial | 3/4 checks |

**Overall:** ⚠️ Partial — 16/24 total checks passed (~67%)

---

## Reliability

### ✅ Compliant
- `azurerm_network_ddos_protection_plan.this` provisioned and attached to `azurerm_virtual_network.this` via the `ddos_protection_plan` block with `enable = true`
- `azurerm_subnet.public` (`10.10.1.0/24`) carved from the protected VNet — all public-facing resources in this subnet inherit DDoS protection
- `azurerm_log_analytics_workspace.this` with 90-day retention provides durable telemetry for post-attack analysis
- Tags include `Environment`, `Owner`, `CostCenter` to support incident ownership

### ❌ Gaps
- No `azurerm_monitor_metric_alert` on DDoS attack metrics (e.g., `UnderDDoSAttack`, `DroppedPackets`) — no automated alerting for active attacks

---

## Security

### ✅ Compliant
- `azurerm_network_ddos_protection_plan.this` attached directly to the VNet — platform-level volumetric and protocol attack mitigation active
- `azurerm_user_assigned_identity.main` defined for managed identity access pattern
- `azurerm_monitor_diagnostic_setting.main` configured with `allLogs` and `AllMetrics` for the DDoS plan
- `DataClassification = "internal"` applied to all resources

### ❌ Gaps
- No `azurerm_network_security_group` on `snet-public` — DDoS Protection does not replace layer-4/7 filtering; NSG rules needed to restrict expected traffic profiles
- No WAF (`azurerm_web_application_firewall_policy`) — DDoS Standard protects at L3/L4; application-layer (L7) protection requires WAF in front of public endpoints

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` (consumption-based) with 90-day retention (adequate for security analysis)

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `azurerm_network_ddos_protection_plan` carries a flat monthly commitment (~$2,944/month for Standard plan) — no cost documentation or approval gate in the pattern
- No tagging differentiation between DDoS plan cost centre and workload cost centre

---

## Operational Excellence

### ✅ Compliant
- `output "ddos_plan_id"` and `output "vnet_id"` exported for cross-stack references
- Consistent tag schema across all resources
- `azurerm_monitor_diagnostic_setting.main` ships plan telemetry to Log Analytics
- Terraform provider pinned to `~> 3.0`

### ❌ Gaps
- Broken reference: `azurerm_monitor_diagnostic_setting.main` references `azurerm_network_ddos_protection_plan.main` and `azurerm_log_analytics_workspace.main` but the declared names are `.this` — file fails `terraform validate`

---

## Performance Efficiency

### ✅ Compliant
- DDoS Protection Plan provides automatic traffic scrubbing with no throughput ceiling on the customer side
- Log Analytics `PerGB2018` scales with ingestion volume
- `azurerm_virtual_network.this` address space `10.10.0.0/16` provides ample IP space for growth

### ❌ Gaps
- No Traffic Analytics (`azurerm_network_watcher_flow_log`) configured on `snet-public` — cannot baseline traffic patterns to tune DDoS adaptive policies

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken `.main` references in diagnostic setting | Rename diagnostic setting references to use `.this` resource names | [ ] |
| High | No DDoS attack alerts | Add `azurerm_monitor_metric_alert` on `UnderDDoSAttack` and `DroppedPackets` metrics | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No NSG on public subnet | Add `azurerm_network_security_group` restricting inbound to expected ports only | [ ] |
| Medium | No WAF for L7 protection | Document requirement for `azurerm_web_application_firewall_policy` on Application Gateway/Front Door | [ ] |
| Low | No Traffic Analytics | Add `azurerm_network_watcher_flow_log` for `snet-public` to baseline normal traffic | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~67% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure DDoS Network Protection Plan has a significant flat monthly cost (~$2,944/month as of 2024); ensure budget approval before deploying to prod.
- DDoS IP Protection (per-IP SKU, ~$199/IP/month) is an alternative for protecting individual public IP addresses without the plan cost; the pattern currently deploys the full plan — verify which SKU is intended.
- The broken `.main` reference in `azurerm_monitor_diagnostic_setting` is a pre-existing bug that prevents `terraform apply` from succeeding.
