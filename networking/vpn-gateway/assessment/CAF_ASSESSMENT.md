# CAF Assessment — VPN Gateway

**Last assessed:** 2026-10-02

The assessment below describes the October deployment. The current starter uses VpnGw1AZ with a zone-redundant Standard public IP.
**Pattern:** `networking/vpn-gateway/`
**Source:** https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-about-vpngateways
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/7 |
| Security | ⚠️ Partial | 3/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 2/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 14/31 checks passed (~45%)

---

## Reliability

### ✅ Compliant
- Standard Static public IP (correct for VPN gateway)
- Correct `/27` GatewaySubnet
- RouteBased VPN type

### ❌ Gaps
- Diagnostic settings reference `azurerm_virtual_network_gateway.main` but resource is declared as `.this` — **deployment blocker**
- `active_active = false` — single gateway instance, no HA
- No LocalNetworkGateway or VPN connection defined — no on-premises connectivity
- VpnGw1 SKU (no AZ variant `VpnGw1AZ`) — no zone redundancy

---

## Security

### ✅ Compliant
- Standard Static public IP
- RouteBased VPN type (IKEv2 support)
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch — deployment blocker
- `enable_bgp = false` — static routing (less secure than BGP dynamic routing)
- No Local Network Gateway or connection — VPN topology incomplete
- No Key Vault for pre-shared key storage
- VpnGw1 (non-AZ) — no zone-redundant gateway

---

## Cost Optimization

### ✅ Compliant
- VpnGw1 SKU (appropriate for basic connectivity)
- Standard Static public IP
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- VPN gateway has significant hourly cost even when idle

---

## Operational Excellence

### ✅ Compliant
- Correct GatewaySubnet naming and sizing
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — deployment blocker
- No Local Network Gateway or VPN connection defined — pattern is incomplete
- UAI has `local.tags` inconsistency (vs `local.common_tags`)
- No monitor alert for gateway health or tunnel status

---

## Performance Efficiency

### ✅ Compliant
- VpnGw1 supports up to 650 Mbps
- RouteBased VPN type supports multiple tunnels

### ❌ Gaps
- No BGP (`enable_bgp = false`) — dynamic routing not available
- `active_active = false` — single active tunnel, lower throughput and no HA
- No zone-redundant SKU (`VpnGw1AZ`)

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_virtual_network_gateway.main` → `azurerm_virtual_network_gateway.this` in diagnostic settings |
| High | No on-premises connectivity | Add `azurerm_local_network_gateway` + `azurerm_virtual_network_gateway_connection` to complete VPN tunnel |
| High | Enable BGP | Set `enable_bgp = true` and configure `bgp_settings { asn = 65515 }` for dynamic routing |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | Active-passive | Set `active_active = true` and add second public IP for HA |
| Low | Upgrade to AZ SKU | Change `VpnGw1` → `VpnGw1AZ` for zone-redundant gateway |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~45% | Initial assessment. Gateway deployed but no on-premises connectivity defined — pattern functionally incomplete. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- VPN Gateway without a Local Network Gateway and connection is a gateway with no tunnels — functionally incomplete.
- `VpnGw1AZ` adds approximately $0.05/hour vs `VpnGw1` — zone redundancy is cost-effective for the reliability improvement.
- BGP should always be enabled for production VPN gateways — static routing does not support failover or multi-site redundancy.
