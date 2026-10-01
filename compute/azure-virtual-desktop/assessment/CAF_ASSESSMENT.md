# CAF Assessment — Azure Virtual Desktop

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-virtual-desktop/`
**Source:** https://learn.microsoft.com/en-us/azure/virtual-desktop/overview
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 5/6 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 20/31 checks passed (~65%)

---

## Reliability

### ✅ Compliant
- Full AVD control plane: Host Pool, Application Group, Workspace
- AAD Kerberos FSLogix storage share integration
- User-assigned managed identity with RBAC to Storage and Key Vault
- NSG with RDP source filtering (`WindowsVirtualDesktop` service tag)
- Diagnostic settings on Host Pool and Workspace

### ❌ Gaps
- Static VM count — no autoscale
- Key Vault and Storage network ACLs allow public traffic (`default_action = "Allow"`)
- No availability zone on session host VMs

---

## Security

### ✅ Compliant
- NSG restricts RDP to `WindowsVirtualDesktop` service tag only (no direct RDP from internet)
- AAD Kerberos for FSLogix (modern authentication — no NTLM)
- User-assigned managed identity with scoped RBAC
- `DataClassification = "Confidential"` — highest classification
- Diagnostic settings on Host Pool and Workspace
- All 6 mandatory CAF tags present

### ❌ Gaps
- Key Vault and Storage `default_action = "Allow"` — public network access open
- Admin password passed as plain variable — Key Vault reference required for production
- No private endpoint for Key Vault or Storage
- No disk encryption set on session host VMs

---

## Cost Optimization

### ✅ Compliant
- User-assigned identity avoids per-VM managed identity overhead
- Scoped RBAC (no over-privileged roles)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — AVD session host VMs have significant hourly cost
- Static VM count — no auto-start/stop based on user sessions

---

## Operational Excellence

### ✅ Compliant
- Full AVD control plane as code (Host Pool, App Group, Workspace)
- Diagnostic settings on Host Pool and Workspace
- AAD Kerberos FSLogix for modern authentication
- All 6 CAF tags present

### ❌ Gaps
- No monitor alert for session host health or connection failures

---

## Performance Efficiency

### ✅ Compliant
- FSLogix profile containers for fast user profile loading
- Dedicated subnet for session hosts

### ❌ Gaps
- No autoscale for session hosts (no AVD scaling plan)
- No accelerated networking on session host NICs
- Static VM count

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | Admin password plain variable | Replace admin password variable with Key Vault reference: `admin_password = data.azurerm_key_vault_secret.admin.value` |
| High | Network ACLs open | Set `default_action = "Deny"` on Key Vault and Storage `network_rules`; add VNet service endpoints |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No autoscale | Add AVD Scaling Plan (`azurerm_virtual_desktop_scaling_plan`) for session host auto-start/stop |
| Low | No disk encryption | Add `azurerm_disk_encryption_set` for session host OS disks |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~65% | Initial assessment. Strong NSG and AAD Kerberos posture; network ACLs and admin password handling are primary security gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
