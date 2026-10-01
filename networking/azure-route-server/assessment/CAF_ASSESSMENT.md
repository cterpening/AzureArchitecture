# CAF Assessment — Azure Route Server

**Last assessed:** 2026-10-02
**Pattern:** `networking/azure-route-server/`
**Source:** https://learn.microsoft.com/en-us/azure/route-server/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ⚠️ Partial | 3/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 15/29 checks passed (~52%)

---

## Reliability

### ✅ Compliant
- Standard SKU Route Server (zone-redundant by default)
- `branch_to_branch_traffic_enabled = true` for hub-spoke route exchange
- Correct `/27` `RouteServerSubnet` sizing
- Standard Static public IP

### ❌ Gaps
- Diagnostic settings reference `azurerm_route_server.main` but resource is declared as `.this` — **deployment blocker**
- No BGP peer (`azurerm_route_server_bgp_connection`) defined — route server has no NVA to exchange routes with
- UAI created but not attached to route server

---

## Security

### ✅ Compliant
- Standard SKU (zone-redundant)
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- UAI not attached to route server resource
- No BGP peer — routing topology incomplete
- No NSG on route server subnet (not required by service, but no explicit deny for other traffic)

---

## Cost Optimization

### ✅ Compliant
- Standard SKU Route Server
- Standard Static public IP
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- `branch_to_branch_traffic_enabled = true` correctly configured
- Correct subnet naming (`RouteServerSubnet`)
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- No BGP peer — route exchange not operational
- No monitor alert for BGP session health

---

## Performance Efficiency

### ✅ Compliant
- Standard SKU supports up to 8 BGP peers and 1000 routes per peer
- Zone-redundant deployment

### ❌ Gaps
- No BGP peer to exchange routes with
- No NVA or VPN gateway connection shown

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_route_server.main` → `azurerm_route_server.this` in diagnostic settings |
| High | No BGP peer | Add `azurerm_route_server_bgp_connection` with NVA peer IP and ASN |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | UAI not wired | Attach UAI to route server once confirmed provider supports it |
| Low | No BGP alert | Add `azurerm_monitor_metric_alert` for BGP peer state |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. Route Server correctly deployed; BGP peer and diagnostic ref are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Route Server without a BGP peer is a shell — the pattern needs at least one `azurerm_route_server_bgp_connection` pointing to an NVA (Cisco, Palo Alto, etc.) or VPN gateway to be functional.
- Route Server itself does not perform routing — it only synchronizes routes between the NVA and the Azure SDN fabric.
