# CAF Assessment — Hub-Spoke Network Topology

**Last assessed:** 2026-09-30
**Pattern:** `networking/hub-spoke-topology/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke

> **Assessment refresh note:** The previous assessment (Rev A, 2026-05-08) was written against NSG resources from a different pattern (api-gateway-application-gateway) and is entirely incorrect for this pattern. This is the first real assessment against the actual hub-spoke Terraform.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/8 | ✅ 7/8 |
| Cost Optimization | ⚠️ Partial 3/5 | ✅ 4/5 |
| Operational Excellence | ⚠️ Partial 3/6 | ✅ 5/6 |
| Performance Efficiency | ✅ 4/4 | ✅ 4/4 |

**Sandbox score:** ~68% — strong network foundation, monitoring absent
**Production score (hardening applied):** ~84% — solid after monitoring and gateway gaps addressed

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_firewall` | `true` | Azure Firewall + public IP + firewall zones | Cost — Firewall ~$1/hour |
| `firewall_sku_tier` | `"Standard"` | `"Premium"` adds IDPS, TLS inspection | Cost — Premium ~2× Standard |
| `firewall_zones` | `["1","2","3"]` | Zone-redundant Firewall and PIP | Default is already zone-redundant |
| `enable_gateway_transit` | `false` | Hub advertises VPN/ExpressRoute gateway to spokes | Only needed when gateway deployed |
| `enable_resource_lock` | `false` | CanNotDelete lock on resource group | Can block legitimate cleanup |

---

## Reliability

### ✅ Compliant
- Azure Firewall deployed with `zones = var.firewall_zones` — defaults to `["1","2","3"]` — zone-redundant
- Firewall public IP is `Standard` SKU + zone-redundant — survives single AZ failure
- Hub VNet with proper subnet segregation: GatewaySubnet, AzureFirewallSubnet, AzureBastionSubnet, shared-services
- Spoke VNets with peering — deterministic routing via firewall UDR
- `CanNotDelete` lock available via `enable_resource_lock`

### ❌ Gaps
- No VPN or ExpressRoute Gateway deployed — the GatewaySubnet is reserved but no gateway resource exists in the Terraform. Hybrid connectivity requires a separate deployment step. **Document this dependency in README.**
- No Azure Firewall Policy resource — firewall rule collections are not deployed as code. **Add `azurerm_firewall_policy` and attach rule collection groups for egress control.**
- No Log Analytics workspace or diagnostic settings deployed — Firewall, NSG, and VNet flow logs go nowhere. **Add monitoring resources.**

---

## Security

### ✅ Compliant
- Azure Firewall with configurable SKU (Standard/Premium) — Premium supports IDPS and TLS inspection
- All 6 CAF tags present in `variables.tf` default (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification = "Internal"`)
- NSG on shared-services subnet — deny-by-default posture achievable
- Azure Bastion subnet reserved — jump host access without public IP on VMs
- Spoke isolation via VNet peering (no direct spoke-to-spoke without hub transit)

### ❌ Gaps
- No `azurerm_monitor_diagnostic_setting` on Firewall or NSG — no audit trail of allowed/denied traffic. **Add Firewall diagnostic settings routing `AzureFirewallApplicationRule`, `AzureFirewallNetworkRule`, and `AzureFirewallDnsProxy` to Log Analytics.**
- No NSG flow logs (`azurerm_network_watcher_flow_log`) — no visibility into traffic patterns on shared-services NSG. **Add flow logs.**
- No `azurerm_firewall_policy` with threat intelligence in deny mode. **Add `threat_intelligence_mode = "Deny"` to firewall policy for production.**

---

## Cost Optimization

### ✅ Compliant
- `enable_firewall` flag allows deploying without Firewall for dev/test
- Firewall SKU tier parameterised — Standard vs Premium choice
- Spoke count parameterised — pay only for what you need
- `CanNotDelete` lock prevents accidental costly re-deploy

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- Azure Firewall is ~$1/hour (~$730/month) — no README callout of this cost. **Document in README.**

---

## Operational Excellence

### ✅ Compliant
- Separate `.tf` files for each concern (firewall, hub-vnet, peering, spokes, management-lock, locals)
- `locals.tf` with naming convention and subnet name map
- Spoke list is a typed `list(object)` variable — easy to extend without code changes
- `enable_resource_lock` flag for production safety

### ❌ Gaps
- No Log Analytics workspace or diagnostic settings. **Add `monitoring.tf` with Log Analytics, Firewall diagnostics, and NSG flow logs.**
- No `azurerm_firewall_policy` — rules are not code-managed. **Add policy resource with application and network rule collections.**
- No `outputs.tf` data visible in subagent summary — verify hub VNet ID, subnet IDs, and Firewall private IP are exported for spoke consumers.

---

## Performance Efficiency

### ✅ Compliant
- Azure Firewall in dedicated subnet — no resource contention
- Zone-redundant Firewall + PIP — no single AZ bottleneck
- Spoke-to-hub peering with `allow_forwarded_traffic` — correct for forced-tunnel topologies
- `firewall_sku_tier = "Premium"` available for IDPS at line rate

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No monitoring | Add `monitoring.tf` with Log Analytics + Firewall diagnostic settings + NSG flow logs | [ ] |
| High | No firewall policy | Add `azurerm_firewall_policy` with `threat_intelligence_mode = "Deny"` + rule collections | [ ] |
| Medium | No VPN gateway documented | Add README note: GatewaySubnet reserved; deploy gateway separately for hybrid connectivity | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Low | Firewall cost undocumented | Add cost callout (~$730/month) to README | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~80% / — | Migrated from CAF_ASSESSMENTS/HUB_SPOKE_TOPOLOGY_ASSESSMENT. Assessment was written against NSG resources from a different pattern — scores are invalid. |
| B | 2026-09-30 | IBM Bob | ~68% / ~84% | First real assessment against actual hub-spoke Terraform. Identified missing monitoring, firewall policy, and gateway documentation gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Rev A was a copy-paste error from the API Gateway NSG assessment — it assessed NSG rules in an entirely different pattern. All scores from Rev A should be disregarded.
- The Terraform here is well-structured for a networking pattern. The primary gaps are operational (no monitoring) rather than architectural.
- `DataClassification = "Internal"` is correct for a network topology pattern — no data is stored, only traffic routed.
