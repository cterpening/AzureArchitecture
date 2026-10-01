# CAF Assessment — DNS Private Resolver

**Last assessed:** 2026-10-02
**Pattern:** `networking/dns-private-resolver/`
**Source:** https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 5/6 |
| Security | ⚠️ Partial | 4/7 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ✅ Compliant | 4/5 |

**Overall:** ⚠️ Partial — 21/29 checks passed (~72%)

---

## Reliability

### ✅ Compliant
- Both inbound and outbound endpoints deployed
- DNS forwarding ruleset with on-premises conditional forwarding
- VNet link to hub VNet for spoke DNS query routing
- Variable validation (env enum, name length/regex)
- Diagnostic settings on DNS resolver

### ❌ Gaps
- No spoke VNet links to forwarding ruleset (hub-only link; spokes cannot forward)

---

## Security

### ✅ Compliant
- Correct subnet delegation for both inbound and outbound endpoints (`/28` subnets)
- Conditional forwarding only — DNS not exposed beyond defined domains
- All 6 mandatory CAF tags present

### ❌ Gaps
- User-assigned identity created but not attached to DNS resolver
- `local.tags` vs `local.common_tags` inconsistency on UAI block
- No spoke VNet links — spoke networks must use hub DNS directly
- No Azure private DNS zone links configured

---

## Cost Optimization

### ✅ Compliant
- DNS resolver is low-cost
- Minimal supporting resources
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Most complete DNS resolver pattern: both endpoints + ruleset + forwarding rule + VNet link
- Dynamic `target_dns_servers` block (supports multiple on-premises IPs)
- Variable validation prevents misconfiguration
- All 6 CAF tags present

### ❌ Gaps
- `local.tags` / `local.common_tags` inconsistency on UAI block — minor naming bug

---

## Performance Efficiency

### ✅ Compliant
- Both endpoints deployed for bi-directional DNS query forwarding
- Forwarding ruleset with conditional forwarding reduces unnecessary Azure DNS queries
- VNet link ensures hub VNet uses local resolver (low latency)

### ❌ Gaps
- No spoke VNet links — spokes pay cross-region DNS latency or require individual configuration

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No spoke VNet links | Add `azurerm_private_dns_resolver_virtual_network_link` for each spoke VNet (use `for_each` over a spoke VNet ID list variable) |
| Medium | UAI not attached | Confirm if DNS resolver supports UAI; if so, add `identity` block; if not, remove UAI |
| Low | Tag inconsistency | Change UAI block `tags = local.tags` → `tags = local.common_tags` for consistency |
| Low | No DNS zone links | Add `azurerm_private_dns_zone_virtual_network_link` for key Azure private DNS zones |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~72% | Initial assessment. Most complete DNS resolver pattern; spoke VNet links and budget alert are primary improvements. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the most complete DNS resolver pattern in the repo (compare with `networking/azure-private-dns-resolver` which only has an inbound endpoint). Consider pointing pattern consumers to this one.
- Spoke VNet links can be added with a `for_each` loop over a `spoke_vnet_ids` variable — a minimal change for significant operational improvement.
