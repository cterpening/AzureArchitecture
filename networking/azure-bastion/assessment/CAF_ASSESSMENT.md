# CAF Assessment — Azure Bastion

**Last assessed:** 2026-10-02
**Pattern:** `networking/azure-bastion/`
**Source:** https://learn.microsoft.com/en-us/azure/bastion/bastion-overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/6 |
| Security | ⚠️ Partial | 3/7 |
| Cost Optimization | ⚠️ Partial | 2/5 |
| Operational Excellence | ⚠️ Partial | 2/5 |
| Performance Efficiency | ⚠️ Partial | 2/5 |

**Overall:** ⚠️ Partial — 11/28 checks passed (~39%)

---

## Reliability

### ✅ Compliant
- User-assigned managed identity created
- Diagnostic settings wired (for Bastion host)

### ❌ Gaps
- `main.tf` is a stub — `azurerm_bastion_host` resource not present
- No `AzureBastionSubnet` definition visible
- No public IP for Bastion defined

---

## Security

### ✅ Compliant
- User-assigned managed identity created
- All 6 mandatory CAF tags present
- Diagnostic settings configured for Bastion

### ❌ Gaps
- Core resource (`azurerm_bastion_host`) not in `main.tf`
- No `AzureBastionSubnet` (`/26` minimum required) defined
- No NSG on Bastion subnet (required for Bastion operation)
- No VNet defined in `main.tf`

---

## Cost Optimization

### ✅ Compliant
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — Bastion Standard SKU has significant hourly cost
- Bastion SKU (Basic vs Standard) not defined

---

## Operational Excellence

### ✅ Compliant
- Diagnostic settings for Bastion configured
- All 6 CAF tags present

### ❌ Gaps
- Core resources absent from `main.tf`
- No monitor alert for failed Bastion sessions

---

## Performance Efficiency

### ✅ Compliant
- Bastion Standard SKU supports native client, file transfer, and session recording

### ❌ Gaps
- SKU not defined in `main.tf`
- No scale unit configuration for Standard SKU
- Pattern is a stub — performance cannot be assessed

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Pattern is a stub | Add `azurerm_virtual_network`, `azurerm_subnet` (`AzureBastionSubnet`, min `/26`), `azurerm_public_ip` (Standard Static), `azurerm_bastion_host` (Standard SKU) to `main.tf` |
| High | No NSG | Add `azurerm_network_security_group` for Bastion subnet with required inbound (443 from Internet, 443 from GatewayManager) and outbound (443 to VirtualNetwork, 8080/5701 to AzureCloud) rules |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | UAI not wired | Once Bastion host added, attach UAI via identity block |
| Low | No session alert | Add `azurerm_monitor_metric_alert` for Bastion session count anomalies |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~39% | Initial assessment. Stub pattern — Bastion host resource not implemented. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Azure Bastion requires a specific `/26` subnet named exactly `AzureBastionSubnet` — this is not flexible.
- Required NSG rules for Bastion are well-documented by Microsoft and must be exact — incorrect NSG rules will break Bastion connectivity.
- Standard SKU enables native client (RDP/SSH from local machine), session recording, and IP-based connection — recommended over Basic for production.
