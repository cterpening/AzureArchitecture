# CAF Assessment — Enterprise-Scale Landing Zone

**Last assessed:** 2026-10-03
**Pattern:** `governance/enterprise-scale-landing-zone/`
**Source:** https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/enterprise-scale/architecture
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/5 |
| Security | ✅ Compliant | 6/6 |
| Cost Optimization | ⚠️ Partial | 4/5 |
| Operational Excellence | ✅ Compliant | 6/6 |
| Performance Efficiency | ✅ Compliant | 4/4 |

**Overall:** ✅ Compliant — 25/26 checks passed (~96%)

---

## Reliability

### ✅ Compliant
- Hub VNet with dedicated `GatewaySubnet` and `AzureFirewallSubnet`
- Azure Firewall Standard (centralised egress) — single point of control
- Log Analytics workspace with 90-day retention (production-grade)
- Diagnostic settings on Azure Firewall capturing application + network rule logs and all metrics
- Management group hierarchy (landing-zone → platform + workloads) for organised blast-radius control

---

## Security

### ✅ Compliant
- Azure Firewall Standard deployed in hub for centralised egress inspection
- Management group policy assignment enforcing tag requirements on workloads MG
- All 6 CAF tags applied via `merge()` — extensible and consistent
- UAMI (`id-enterprise-scale-landing-zone`) provisioned for workload identity
- `data.azurerm_client_config.current` and `data.azurerm_subscription.current` for tenant-aware configuration
- `DataClassification = "Internal"` hardcoded in common tags

---

## Cost Optimization

### ✅ Compliant
- Azure Firewall Standard SKU (not Premium) — appropriate for baseline landing zone
- Static public IP (Standard SKU) — correctly paired with Standard Firewall
- Log Analytics on `PerGB2018` (consumption-based)
- `random_string.suffix` prevents naming collisions without extra resources

### ❌ Gaps
- No consumption budget on any of the three resource groups

---

## Operational Excellence

### ✅ Compliant
- All 6 CAF tags applied consistently with `merge()` for extensibility
- Management group hierarchy exposes IDs via outputs for downstream consumption
- Azure Firewall diagnostic setting streams logs to Log Analytics
- Input variable validation (regex + enum) prevents misconfiguration
- `resource_suffix` variable supports deterministic vs random naming
- Outputs expose all key resource IDs (MG IDs, VNet ID, Firewall IP, Log Analytics ID)

---

## Performance Efficiency

### ✅ Compliant
- Azure Firewall Standard scales automatically — no manual capacity planning
- Hub-spoke topology centralises traffic without introducing bottlenecks
- Log Analytics `PerGB2018` scales with ingestion volume

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Medium | No consumption budget | Add `azurerm_consumption_budget_resource_group` for each of connectivity, identity, and management RGs |
| Low | Firewall is Standard tier | For production with TLS inspection, upgrade to Premium and add `azurerm_firewall_policy` |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~96% | Initial assessment. Most complete governance pattern in the repo — management groups, hub VNet, Firewall, Policy, Log Analytics, and UAMI all present. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the reference implementation for CAF enterprise-scale in this sandbox. Other governance patterns should be measured against this baseline.
- The `enforce = false` on the policy assignment is appropriate for initial rollout but should be changed to `true` once tag compliance is baselined.
- Azure Firewall Premium with TLS inspection and IDPS is recommended for production workloads handling sensitive data.
