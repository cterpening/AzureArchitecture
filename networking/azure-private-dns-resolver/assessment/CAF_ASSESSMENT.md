# CAF Assessment — Azure Private DNS Resolver

**Last assessed:** 2026-10-02
**Pattern:** `networking/azure-private-dns-resolver/`
**Source:** https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview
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
- Correct subnet delegation for DNS resolver inbound endpoint (`/28` minimum)
- Inbound endpoint IP output exposed for downstream VNet configuration
- User-assigned managed identity created

### ❌ Gaps
- Diagnostic settings reference `azurerm_private_dns_resolver.main` but resource is declared as `.this` — **deployment blocker**
- Only inbound endpoint defined — no outbound endpoint for conditional forwarding to on-premises
- No DNS forwarding ruleset or spoke VNet links

---

## Security

### ✅ Compliant
- Correct `/28` subnet sizing for DNS resolver (minimum requirement met)
- User-assigned managed identity created
- All 6 mandatory CAF tags present

### ❌ Gaps
- Resource reference mismatch in diagnostic settings — deployment blocker
- UAI created but not attached to DNS resolver resource
- No outbound endpoint — on-premises DNS forwarding not implemented
- No DNS forwarding ruleset or VNet links

---

## Cost Optimization

### ✅ Compliant
- DNS Private Resolver is relatively low-cost
- Minimal resource footprint
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Inbound endpoint IP exported as output for downstream use
- Correct subnet delegation documented in code
- All 6 CAF tags present

### ❌ Gaps
- Resource reference mismatch — highest-priority fix
- No outbound endpoint, forwarding ruleset, or VNet links — pattern is functionally incomplete for hub-spoke DNS scenarios
- No monitor alert for DNS query failures

---

## Performance Efficiency

### ✅ Compliant
- Inbound endpoint deployed in dedicated `/28` subnet
- DNS resolver reduces DNS query latency for private zone resolution

### ❌ Gaps
- No outbound endpoint — cannot forward queries to on-premises DNS
- No forwarding ruleset — conditional forwarding not configured
- No spoke VNet links — resolver cannot serve spoke networks

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Resource ref mismatch | Change `azurerm_private_dns_resolver.main` → `azurerm_private_dns_resolver.this` in diagnostic settings |
| High | No outbound endpoint | Add `azurerm_subnet` (outbound, delegated) + `azurerm_private_dns_resolver_outbound_endpoint` |
| High | No forwarding ruleset | Add `azurerm_private_dns_resolver_dns_forwarding_ruleset` + forwarding rules for on-premises domains |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No VNet links | Add `azurerm_private_dns_resolver_virtual_network_link` for spoke VNets |
| Low | UAI not wired | Attach UAI to DNS resolver resource once confirmed supported |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~52% | Initial assessment. Inbound endpoint correctly deployed; outbound forwarding and diagnostic ref are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The pattern overlaps significantly with `networking/dns-private-resolver` which is more complete (has both endpoints, forwarding ruleset, and VNet link). Consider consolidating these two patterns.
- Without the outbound endpoint and forwarding ruleset, this pattern only handles Azure-to-Azure private DNS — on-premises DNS forwarding is not possible.
