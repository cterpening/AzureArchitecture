# CAF Assessment — ExpressRoute + VPN Failover

**Last assessed:** 2026-10-02
**Pattern:** `networking/expressroute-vpn-failover/`
**Source:** https://learn.microsoft.com/en-us/azure/expressroute/use-s2s-vpn-as-backup-for-expressroute
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 4/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 4/6 |

**Overall:** ⚠️ Partial — 18/32 checks passed (~56%)

---

## Reliability

### ✅ Compliant
- Active-active VPN gateway with BGP enabled
- Three Standard Static public IPs for gateway HA
- `DataClassification = "Confidential"` — strongest classification in networking group
- Hub VNet with GatewaySubnet deployed

### ❌ Gaps
- Diagnostic settings target `azurerm_express_route_circuit.main` which does not exist — **dangling reference**
- ExpressRoute circuit is a provider-managed resource not defined in Terraform
- No `azurerm_local_network_gateway` or VPN connection to on-premises
- ExpressRoute gateway is active-passive (not active-active)

---

## Security

### ✅ Compliant
- Active-active VPN with BGP (dynamic routing, no static key dependencies)
- `DataClassification = "Confidential"` — highest data classification
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Dangling diagnostic reference to non-existent ER circuit
- No VPN connection shared key / Key Vault integration
- No local network gateway (no on-premises connectivity defined)
- UAI tag inconsistency (`local.tags` vs `local.common_tags`)

---

## Cost Optimization

### ✅ Compliant
- Standard SKU gateways (appropriate for ER+VPN coexistence)
- Variable-driven gateway SKU
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — ER + VPN gateways have significant hourly cost
- Active-active VPN doubles gateway costs

---

## Operational Excellence

### ✅ Compliant
- Active-active VPN with BGP is production-ready
- Hub VNet with proper GatewaySubnet sizing
- All 6 CAF tags present

### ❌ Gaps
- Dangling diagnostic reference — fix before deployment
- No local network gateway or VPN connection — on-premises connectivity incomplete
- UAI tag inconsistency (`local.tags` vs `local.common_tags`)

---

## Performance Efficiency

### ✅ Compliant
- Active-active VPN for higher throughput and HA
- BGP enables dynamic route exchange (avoids manual route table maintenance)
- Standard SKU supports high-throughput scenarios

### ❌ Gaps
- ER gateway is active-passive — throughput limited to single gateway instance
- No ExpressRoute circuit defined — maximum bandwidth unknown

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Dangling diagnostic ref | Remove `azurerm_monitor_diagnostic_setting` targeting ER circuit, or add `azurerm_express_route_circuit` resource if it should be Terraform-managed |
| High | No VPN connection | Add `azurerm_local_network_gateway` + `azurerm_virtual_network_gateway_connection` for both active-active VPN instances |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Key Vault for PSK | Add `azurerm_key_vault_secret` to store VPN pre-shared key; reference in connection resource |
| Low | Tag inconsistency | Change UAI `tags = local.tags` → `tags = local.common_tags` |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~56% | Initial assessment. Active-active VPN with BGP is production-grade; missing VPN connection and dangling ER diagnostic ref are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- ExpressRoute circuits are typically pre-existing provider-managed resources — it is correct that the circuit itself is not managed by this Terraform pattern. The diagnostic setting targeting it should either be removed or documented as requiring the circuit resource ID as input.
- The VPN pre-shared key must not be stored in Terraform state in plain text — use Key Vault and reference it at deployment time.
