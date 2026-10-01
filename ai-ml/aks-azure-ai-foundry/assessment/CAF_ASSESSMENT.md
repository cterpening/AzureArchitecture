# CAF Assessment — AKS + Azure AI Foundry

**Last assessed:** 2026-10-02
**Pattern:** `ai-ml/aks-azure-ai-foundry/`
**Source:** https://learn.microsoft.com/en-us/azure/ai-studio/how-to/deploy-models-serverless-aks
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 4/7 |
| Security | ⚠️ Partial | 5/8 |
| Cost Optimization | ⚠️ Partial | 3/6 |
| Operational Excellence | ✅ Compliant | 6/7 |
| Performance Efficiency | ✅ Compliant | 5/6 |

**Overall:** ⚠️ Partial — 23/34 checks passed (~68%)

---

## Reliability

### ✅ Compliant
- AKS node pool autoscaling enabled
- Multi-module structure with VNet isolation
- Log Analytics workspace always deployed
- Diagnostic settings on AKS cluster

### ❌ Gaps
- No private cluster configuration on AKS (API server publicly accessible)
- No private endpoints for Key Vault, ACR, or OpenAI
- Network policy not explicitly configured on AKS cluster (pod-level network controls absent)

---

## Security

### ✅ Compliant
- User-assigned managed identities with Azure RBAC across AKS and AI services
- Comprehensive diagnostic settings via Log Analytics
- All 6 mandatory CAF tags present
- Key Vault CSI driver configured on AKS
- ACR integrated with AKS via RBAC (AcrPull role assignment)

### ❌ Gaps
- AKS API server is public (no `private_cluster_enabled = true`)
- No private endpoints for Key Vault, ACR, or OpenAI account
- Key Vault soft-delete purge enabled on destroy in provider config — acceptable for sandbox but not production

---

## Cost Optimization

### ✅ Compliant
- AKS autoscaler prevents over-provisioning
- Log Analytics on PerGB2018
- Standard SKU OpenAI

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No node pool spot/preemptible configuration for non-critical workloads
- No OpenAI token quota alerts

---

## Operational Excellence

### ✅ Compliant
- Multi-module Terraform structure (network, compute, ai services separate)
- Comprehensive diagnostic settings on AKS and AI services
- Log Analytics workspace dedicated to workload
- All 6 CAF tags applied consistently
- User-assigned identity naming follows CAF convention

### ❌ Gaps
- No monitor alert rules (diagnostics captured but no proactive alerting)

---

## Performance Efficiency

### ✅ Compliant
- AKS node pool autoscaling configured
- System and user node pools separated
- OpenAI model capacity variable-driven
- Key Vault CSI driver avoids secret injection latency

### ❌ Gaps
- No Horizontal Pod Autoscaler (HPA) configuration for AI inference pods

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| High | AKS API server public | Add `private_cluster_enabled = true` and `private_dns_zone_id` in AKS cluster block |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No PEs for Key Vault/ACR/OpenAI | Add `azurerm_private_endpoint` resources with DNS zone groups for each service |
| Medium | No network policy | Add `network_policy = "azure"` or `"calico"` to AKS `network_profile` block |
| Low | No alerting | Add `azurerm_monitor_metric_alert` for AKS node CPU/memory and OpenAI throttling |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~68% | Initial assessment. Strong RBAC and observability posture; AKS private cluster and budget alert are primary gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The multi-module Terraform structure is the most mature in the AI/ML category — worth using as a template.
- AKS private cluster requires a private DNS zone or BYO DNS; plan this before enabling in production.
