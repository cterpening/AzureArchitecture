# CAF Assessment — AGIC AKS (Application Gateway Ingress Controller)

**Last assessed:** 2026-10-02
**Pattern:** `networking/agic-aks/`
**Source:** https://learn.microsoft.com/en-us/azure/application-gateway/ingress-controller-overview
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
- Diagnostic setting wired to Log Analytics (reference present)
- All 6 CAF tags present (via locals)

### ❌ Gaps
- `main.tf` is a near-empty stub — AKS cluster, Application Gateway, and AGIC add-on are all absent
- No VNet, subnet, or NSG defined
- No availability zone configuration

---

## Security

### ✅ Compliant
- All 6 CAF tags present

### ❌ Gaps
- AKS cluster resource not present — identity, RBAC, and network policy posture unknown
- Application Gateway not present — WAF configuration unknown
- No managed identity in `main.tf`
- No private cluster configuration

---

## Cost Optimization

### ✅ Compliant
- Log Analytics deployment implied

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group`
- No compute resources to right-size
- Pattern is too incomplete to assess cost posture

---

## Operational Excellence

### ✅ Compliant
- Diagnostic setting reference present
- All 6 CAF tags present

### ❌ Gaps
- Core resources (AKS, App Gateway, AGIC) not in `main.tf` — operational completeness unknown
- No monitor alert rules

---

## Performance Efficiency

### ✅ Compliant
- Pattern concept (AGIC) provides direct pod routing, eliminating extra kube-proxy hop

### ❌ Gaps
- AGIC add-on not configured in `main.tf`
- No autoscale on Application Gateway or AKS node pool
- No WAF rules for performance vs security tradeoff

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Pattern is a stub | Add `azurerm_virtual_network`, `azurerm_subnet` (AKS + AppGW), `azurerm_kubernetes_cluster` (with `ingress_application_gateway` add-on), `azurerm_application_gateway` (WAF_v2) to `main.tf` |
| High | No managed identity | Add `azurerm_user_assigned_identity` and wire to AKS + App Gateway |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` |
| Medium | No private cluster | Add `private_cluster_enabled = true` to AKS after core resources are added |
| Low | No WAF configuration | Add WAF policy in Prevention mode with OWASP 3.2 ruleset to Application Gateway |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~36% | Initial assessment. Stub pattern — core AGIC resources not implemented. |

_Add a new row each time the assessment is updated. Do not edit previous rows._
