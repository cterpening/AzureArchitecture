# CAF Assessment — Private DNS Zones

**Last assessed:** 2026-10-02
**Pattern:** `networking/private-dns-zones/`
**Source:** https://learn.microsoft.com/en-us/azure/dns/private-dns-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 2/7 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ⚠️ Partial | 2/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 10/28 checks passed (~36%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity created
- Log Analytics workspace deployed
- Diagnostic settings wired (reference to `azurerm_private_dns_zone.main`)

### ❌ Gaps
- `main.tf` is a stub — `azurerm_private_dns_zone` resource not present
- No VNet link from private DNS zone to any VNet
- No DNS records defined

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags present (via locals)

### ❌ Gaps
- Private DNS zone resource not present — security posture unknown
- No VNet link — private zones not resolvable from any VNet
- No access restriction on DNS zone

---

## Cost Optimization

### ✅ Compliant
- Private DNS zones are low-cost (charged per zone + queries)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings and LAW present
- All 6 CAF tags present

### ❌ Gaps
- Core resource absent from `main.tf`
- No VNet links — zones not usable
- No monitor alert for DNS query failures

---

## Performance Efficiency

### ✅ Compliant
- Private DNS zones eliminate need for custom DNS servers for private endpoint resolution

### ❌ Gaps
- No DNS zone or VNet links defined — pattern non-functional

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Pattern is a stub | Add `azurerm_private_dns_zone` for key Azure services (e.g. `privatelink.blob.core.windows.net`, `privatelink.vaultcore.azure.net`, `privatelink.search.windows.net`) |
| High | No VNet links | Add `azurerm_private_dns_zone_virtual_network_link` for hub and spoke VNets per zone |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | UAI not wired | Remove UAI if private DNS zone doesn't support managed identity, or attach to relevant resource |
| Low | No DNS records | Add `azurerm_private_dns_a_record` examples for private endpoint IPs |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~36% | Initial assessment. Stub pattern — private DNS zone resource not implemented. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `networking/private-endpoint-hub` pattern includes private DNS zones with DNS zone groups — use it as a reference for the DNS zone + VNet link implementation.
- A practical Private DNS Zones pattern should provision the standard set of Azure Private Link DNS zones (blob, files, queues, tables, Key Vault, etc.) and link them to the hub VNet.
