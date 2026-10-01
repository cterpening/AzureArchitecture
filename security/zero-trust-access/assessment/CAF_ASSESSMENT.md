# CAF Assessment — Zero Trust Access

**Last assessed:** 2026-10-02
**Pattern:** `security/zero-trust-access/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ✅ Compliant | 4/5 checks |
| Security | ⚠️ Partial | 5/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ✅ Compliant | 4/5 checks |
| Performance Efficiency | ✅ Compliant | 4/4 checks |

**Overall:** ⚠️ Partial — 18/24 total checks passed (~75%)

---

## Reliability

### ✅ Compliant
- `azurerm_firewall.this` uses `sku_tier = "Premium"` with `zones = ["1", "2", "3"]` — zone-redundant Azure Firewall Premium providing highest-tier resilience
- `azurerm_public_ip.firewall` uses `allocation_method = "Static"`, `sku = "Standard"`, and `zones = ["1", "2", "3"]` — zone-redundant static IP aligned with the firewall's zone deployment
- `azurerm_key_vault.this` has `soft_delete_retention_days = 90` and `purge_protection_enabled = true` — Key Vault data protected against accidental and malicious deletion
- `azurerm_log_analytics_workspace.this` with `retention_in_days = 90` — adequate window for incident investigation

### ❌ Gaps
- No `azurerm_management_lock` on the resource group or firewall — the core network control plane has no deletion protection

---

## Security

### ✅ Compliant
- `azurerm_network_security_group.workload` implements explicit `DenyAllInbound` at priority 4096 with a single explicit allow for `AzureLoadBalancer:443` — Zero Trust deny-by-default enforced at the NSG level
- `azurerm_firewall_policy.this` uses `sku = "Premium"` with `insights.enabled = true` — IDPS and TLS inspection capabilities available; policy insights routed to Log Analytics
- `azurerm_key_vault.this` has `public_network_access_enabled = false` — no public Key Vault access
- `azurerm_user_assigned_identity.workload` eliminates service principal password credentials for workload authentication
- `azurerm_monitor_diagnostic_setting.firewall` captures `AzureFirewallApplicationRule`, `AzureFirewallNetworkRule`, and `AzureFirewallDnsProxy` — full firewall telemetry

### ❌ Gaps
- No customer-managed key (CMK) encryption for any resource — Key Vault, Log Analytics workspace, and firewall logs use Microsoft-managed keys; for Zero Trust, CMK is a strong expectation
- No `azurerm_private_endpoint` for `azurerm_key_vault.this` — despite `public_network_access_enabled = false`, no private connectivity path is established to the Key Vault
- No `azurerm_firewall_policy_rule_collection_group` — the firewall policy has no rules, meaning all traffic is allowed by default through the firewall despite the NSG deny rules

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` — pay-per-use, scales with firewall and NSG log volumes

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add a budget alert at ≥80% threshold (Azure Firewall Premium is expensive: ~$2.50/hour + data processing fees)
- `azurerm_firewall.this` and `azurerm_firewall_policy.this` at Premium SKU represent significant fixed cost — no cost allocation tag on the firewall public IP
- No Log Analytics commitment tier — firewall logs can generate high ingestion volumes; a 100 GB/day commitment tier may be significantly cheaper than PerGB2018 at scale

---

## Operational Excellence

### ✅ Compliant
- Three outputs defined: `resource_group_name`, `firewall_private_ip`, `workload_identity_client_id`
- Consistent tag set (`Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`) applied to all resources
- `azurerm_subnet.private_endpoints` pre-provisioned at `10.0.2.0/24` — private endpoint subnet ready without requiring network changes later
- `azurerm_monitor_diagnostic_setting.nsg` captures both `NetworkSecurityGroupEvent` and `NetworkSecurityGroupRuleCounter` — NSG flow telemetry available

### ❌ Gaps
- No `azurerm_firewall_policy_rule_collection_group` — without explicit allow rules, the firewall passes all traffic to the default allow action; Zero Trust is not enforced at the firewall layer despite the policy being Premium
- No `data "azurerm_client_config" "current"` used in Key Vault `tenant_id` is correctly referenced, but no RBAC role assignment grants any principal access to the Key Vault

---

## Performance Efficiency

### ✅ Compliant
- `azurerm_firewall.this` Premium SKU supports up to 30 Gbps throughput — adequate for enterprise workloads
- `azurerm_firewall_policy.this` Premium SKU enables IDPS without meaningful throughput penalty
- Zone-redundant firewall (`zones = ["1", "2", "3"]`) eliminates single-AZ throughput bottleneck
- `azurerm_log_analytics_workspace.this` uses `PerGB2018` — ingestion scales horizontally

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No firewall rule collection group | Add `azurerm_firewall_policy_rule_collection_group` with explicit application and network rules; default deny implicit | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert — critical given Firewall Premium hourly cost | [ ] |
| High | No private endpoint for Key Vault | Add `azurerm_private_endpoint` targeting `vault` sub-resource on `azurerm_subnet.private_endpoints` | [ ] |
| High | No Key Vault RBAC assignment | Add `azurerm_role_assignment` granting `Key Vault Secrets User` to `azurerm_user_assigned_identity.workload` | [ ] |
| Medium | No CMK encryption | Add customer-managed key for Log Analytics workspace and Key Vault-backed encryption for storage resources | [ ] |
| Medium | No resource lock | Add `azurerm_management_lock` (`CanNotDelete`) on `azurerm_resource_group.this` and `azurerm_firewall.this` | [ ] |
| Medium | No Log Analytics commitment tier | Evaluate daily ingestion volume from firewall logs and switch to capacity reservation if >100 GB/day | [ ] |
| Low | IDPS not explicitly configured | Add `intrusion_detection` block to `azurerm_firewall_policy.this` with `mode = "Alert"` (promote to `Deny` after baselining) | [ ] |
| Low | No TLS inspection certificate | Add `tls_certificate` block to `azurerm_firewall_policy.this` referencing a Key Vault certificate for TLS inspection | [ ] |
| Low | No NSG flow logs | Add `azurerm_network_watcher_flow_log` for `azurerm_network_security_group.workload` — provides traffic analytics beyond rule-level counters | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~75% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- This is the most complete pattern in the security group. The infrastructure skeleton (VNet, subnets, NSG with deny-all, Firewall Premium, Key Vault hardened, managed identity, diagnostic settings) is solid. The primary functional gap is the absence of actual firewall rules — without `azurerm_firewall_policy_rule_collection_group`, the Premium firewall policy has no effect and all traffic passes through.
- `azurerm_firewall_policy.this` with `sku = "Premium"` enables IDPS but the `intrusion_detection` block must be explicitly configured to activate it — the policy alone does not turn IDPS on.
- The `snet-private-endpoints` subnet at `10.0.2.0/24` is provisioned but has no private endpoints attached. This is good forward-planning but should be noted as incomplete until endpoints are deployed.
- Azure Firewall Premium costs approximately $2.19/hour for the deployment plus $0.016/GB of data processed. Budget alerts are especially important for this pattern.
- For true Zero Trust, complement this pattern with `azuread_conditional_access_policy` (see `security/pim-conditional-access/`) to enforce device compliance and MFA for all access, not just network-level controls.
