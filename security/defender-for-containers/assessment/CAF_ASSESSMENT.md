# CAF Assessment — Defender for Containers

**Last assessed:** 2026-10-02
**Pattern:** `security/defender-for-containers/`
**Source:** https://learn.microsoft.com/en-us/azure/defender-for-cloud/defender-for-containers-introduction

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 2/5 checks |
| Security | ⚠️ Partial | 3/6 checks |
| Cost Optimization | ❌ Non-compliant | 1/4 checks |
| Operational Excellence | ⚠️ Partial | 3/5 checks |
| Performance Efficiency | ⚠️ Partial | 2/4 checks |

**Overall:** ⚠️ Partial — 11/24 total checks passed (~46%)

---

## Reliability

### ✅ Compliant
- `azurerm_kubernetes_cluster.this` with `microsoft_defender` block wiring the cluster directly to `azurerm_log_analytics_workspace.this` — Defender sensors deployed via managed add-on
- `azurerm_security_center_subscription_pricing.containers` sets `tier = "Standard"` for `Containers` at subscription scope — Defender for Containers active

### ❌ Gaps
- `azurerm_kubernetes_cluster.this` has `node_count = 2` with no `auto_scaler_profile`, no availability zones, and no min/max node count — cluster is not resilient to node failure or load spikes
- Broken reference: `azurerm_monitor_diagnostic_setting.main` references `azurerm_kubernetes_cluster.main` but the cluster is named `.this` — file fails `terraform validate`
- No `azurerm_monitor_metric_alert` on AKS node pool health, pod status, or Defender threat detections

---

## Security

### ✅ Compliant
- `azurerm_kubernetes_cluster.this` uses `identity { type = "SystemAssigned" }` — managed identity for control plane
- `azurerm_security_center_subscription_pricing.containers` enables runtime threat protection at subscription level
- `azurerm_monitor_diagnostic_setting.main` (when reference is corrected) will ship AKS logs to Log Analytics

### ❌ Gaps
- No Azure Container Registry (`azurerm_container_registry`) — no image scanning integration with Defender for Containers; vulnerability assessment requires a registry
- No `azurerm_key_vault` — no secrets management for AKS workloads or service principal credentials
- No network policy (`network_profile` with `network_policy = "azure"` or `"calico"`) — pod-to-pod communication is unrestricted within the cluster
- No private cluster configuration (`private_cluster_enabled = true`) — AKS API server is publicly accessible

---

## Cost Optimization

### ✅ Compliant
- Log Analytics uses `PerGB2018` SKU

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` defined — add budget alert at ≥80% threshold
- `node_count = 2` with `Standard_D2s_v3` runs 24/7; no cluster auto-scaler or spot node pool for cost optimisation in dev
- Log Analytics retention is 30 days — minimum acceptable; Defender for Containers alert investigation often needs 60–90 days

---

## Operational Excellence

### ✅ Compliant
- Consistent tag schema applied to all resources
- `azurerm_security_center_subscription_pricing.containers` enables Defender at subscription scope centrally
- Terraform provider pinned to `~> 3.0`

### ❌ Gaps
- No outputs defined — AKS cluster ID, kube_config, and workspace ID should be exported
- Broken `.main` vs `.this` reference in diagnostic setting prevents `terraform validate`

---

## Performance Efficiency

### ✅ Compliant
- `Standard_D2s_v3` nodes are appropriate for development/test Defender workload validation

### ❌ Gaps
- No cluster autoscaler configured — cannot scale with workload demand
- No resource requests/limits guidance for Defender DaemonSet pods — Defender agent overhead not accounted for in node sizing

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Broken `.main` vs `.this` reference | Fix `azurerm_monitor_diagnostic_setting.main` to reference `azurerm_kubernetes_cluster.this` | [ ] |
| High | No private AKS cluster | Set `private_cluster_enabled = true` and configure private DNS zone | [ ] |
| High | No network policy | Add `network_profile { network_policy = "azure" }` to AKS cluster | [ ] |
| High | No consumption budget | Add `azurerm_consumption_budget_resource_group` with 80% alert | [ ] |
| Medium | No Container Registry | Add `azurerm_container_registry` with `sku = "Standard"` to enable image scanning | [ ] |
| Medium | No cluster autoscaler | Add `auto_scaler_profile` and set `enable_auto_scaling = true` on node pool | [ ] |
| Medium | No Key Vault | Add `azurerm_key_vault` for workload secrets and AKS secret store CSI driver | [ ] |
| Low | No outputs | Export cluster ID, workspace ID, and OIDC issuer URL | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~46% / — | Initial assessment. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Defender for Containers requires the `microsoft_defender` add-on at the AKS cluster level AND `azurerm_security_center_subscription_pricing` for `Containers` at the subscription level; both are present in this pattern.
- Without an Azure Container Registry, the image vulnerability assessment feature of Defender for Containers has no registry to scan — this is a significant gap in the security value delivered by the pattern.
- AKS `System Assigned` identity does not automatically grant `AcrPull` on a registry; an explicit `azurerm_role_assignment` is required when a registry is added.
