# CAF Assessment — AKS Baseline

**Last assessed:** 2026-09-30
**Pattern:** `compute/aks-baseline/`
**Source:** https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks

> **Assessment refresh note:** Previous assessments (Rev A/B) were multi-part Phase 5 documents focused on cost optimization only. This is the first full 5-pillar assessment against the actual Terraform IaC.

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 4/7 | ✅ 6/7 |
| Security | ⚠️ Partial 5/9 | ✅ 7/9 |
| Cost Optimization | ⚠️ Partial 4/7 | ✅ 6/7 |
| Operational Excellence | ✅ 6/7 | ✅ 7/7 |
| Performance Efficiency | ✅ 5/6 | ✅ 6/6 |

**Sandbox score:** ~71% — strong AKS baseline, tag and RBAC gaps
**Production score (hardening applied):** ~86% — near-full compliance

---

## What the feature flags do and why

| Flag | Default | What it enables | Why it's off by default |
|---|---|---|---|
| `enable_auto_scaling` | (parameterised) | Node pool HPA / cluster autoscaler | Cost — fixed node count is predictable |
| `enable_azure_policy` | (parameterised) | Azure Policy add-on for AKS | Governance overhead in dev |
| `enable_key_vault_secrets_provider` | (parameterised) | Secrets Store CSI driver | Requires Key Vault setup |
| `private_cluster` | (parameterised) | Private API server endpoint | Requires VNet DNS configuration |
| `authorized_ip_ranges` | `[]` | Restricts API server access by IP | Empty = all IPs |

---

## Reliability

### ✅ Compliant
- System node pool with `CriticalAddonsOnly` taint — separates system and user workloads
- User node pool separate from system pool — upgrade/scale independently
- Diagnostic settings on AKS cluster — `kube-apiserver`, `kube-audit`, `kube-scheduler`, `kube-controller-manager`, `cluster-autoscaler` log categories
- Log Analytics workspace always deployed
- `user_node_count_min/max` variables enable cluster autoscaler

### ❌ Gaps
- No availability zone configuration on node pools. **Add `zones = ["1","2","3"]` to both system and user `azurerm_kubernetes_cluster_node_pool` resources.**
- No `azurerm_kubernetes_cluster` `maintenance_window` configured — upgrades can occur at any time. **Set a maintenance window for production.**
- Single Log Analytics workspace without retention tuning for audit logs. **Set `retention_in_days = 90` minimum for AKS audit logs.**

---

## Security

### ✅ Compliant
- `kubelet_identity` with user-assigned managed identity
- ACR integrated via RBAC (`AcrPull` role assignment)
- Key Vault Secrets Provider CSI driver available
- Azure Policy add-on available
- `authorized_ip_ranges` variable for API server restriction
- Diagnostic settings routing kube-audit logs to Log Analytics

### ❌ Gaps
- **Tag gap (scan-confirmed):** `variables.tf` uses `var.tags` map with defaults that are missing `Workload`, `Owner`, `CostCenter`, `DataClassification`. **Add all 4 missing tags to the `tags` variable default in `variables.tf`.**
- `authorized_ip_ranges = []` default — API server accessible from any IP. **Default to `["<deployer-IP>/32"]` or document that this must be set for production.**
- No `private_cluster = true` default — API server has public endpoint. **Document private cluster requirement for production in README.**
- No `azurerm_role_assignment` for cluster admin group even though `admin_group_object_ids` variable exists. **Add role assignment resource.**

---

## Cost Optimization

### ✅ Compliant
- Separate system and user node pools — can scale user pool to zero during off-hours
- Cluster autoscaler variables (`user_node_count_min/max`) present
- ACR SKU parameterised
- Log Analytics on `PerGB2018`
- `log_analytics_workspace_sku` variable — can right-size

### ❌ Gaps
- No budget alert. **Add `azurerm_consumption_budget_resource_group`.**
- No spot node pool option. **Add a spot instance user pool variable for batch/fault-tolerant workloads.**
- No node pool auto-scale enabled by default — manual scaling required. **Set `enable_auto_scaling = true` as default with min=1/max=3 for user pool.**

---

## Operational Excellence

### ✅ Compliant
- Separate `.tf` files: aks-cluster, container-registry, monitoring, networking, rbac, resource-group, locals, variables, outputs
- Dynamic `enabled_log` block in diagnostic settings — driven by `local.diagnostic_logs` list
- `AllMetrics` metric category enabled
- Naming convention in `locals.tf`

### ❌ Gaps
- Missing 4 CAF tags in `variables.tf` default (see Security section). **Fix tag defaults.**

---

## Performance Efficiency

### ✅ Compliant
- `azure` CNI network plugin — native pod IP assignment, better performance than kubenet
- System + user node pool separation — system-critical pods on dedicated nodes
- ACR Premium available (geo-replication variable present)
- `vm_size` parameterised for both system and user pools
- Log Analytics with configurable retention — tune for cost vs query performance

### ❌ Gaps
- No HPA (Horizontal Pod Autoscaler) configuration — scaling is at node level only. Document that workload-level autoscaling requires HPA manifests deployed separately.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | Missing 4 tags in `variables.tf` defaults | Add `Workload`, `Owner`, `CostCenter`, `DataClassification` to `tags` default in `variables.tf` | [ ] |
| High | No AZ config on node pools | Add `zones = ["1","2","3"]` to system and user node pool resources | [ ] |
| High | API server open to all IPs | Document `authorized_ip_ranges` requirement; consider non-empty default | [ ] |
| Medium | No budget alert | Add `azurerm_consumption_budget_resource_group` | [ ] |
| Medium | No cluster autoscaler by default | Set `enable_auto_scaling = true` default for user pool | [ ] |
| Low | No maintenance window | Add `maintenance_window` block to `azurerm_kubernetes_cluster` | [ ] |
| Low | No spot node pool option | Add optional spot instance pool variable | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-05-08 | IBM Bob | ~30% cost savings identified / — | Migrated from CAF_ASSESSMENTS. Phase 5 audit focused on cost optimization only. |
| B | 2026-09-30 | IBM Bob | ~71% / ~86% | First full 5-pillar assessment against actual Terraform. Identified tag gaps (scan-confirmed), AZ configuration, and autoscale defaults. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The scan report (`scripts/caf-scan-report.md`) confirms this pattern is missing `Workload`, `Owner`, `CostCenter`, `DataClassification` from its `variables.tf` `tags` default. The `locals.tf` only references `var.tags["Environment"]` for node pool labels — fixing the tag default is the most important single change.
- `subscription_id` is a required variable — no default. This is intentional and correct for a pattern that deploys into a caller-provided subscription.
- The `azuread` provider dependency means this pattern requires Azure AD permissions beyond typical `Contributor` — document in README.
