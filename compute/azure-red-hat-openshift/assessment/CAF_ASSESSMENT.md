# CAF Assessment — Azure Red Hat OpenShift

**Last assessed:** 2026-10-02
**Pattern:** `compute/azure-red-hat-openshift/`
**Source:** https://learn.microsoft.com/en-us/azure/openshift/intro-openshift
**Origin:** azure-architecture-center

---

## Overall Compliance

| Pillar | Status | Score |
|---|---|---|
| Reliability | ⚠️ Partial | 3/6 |
| Security | ⚠️ Partial | 3/8 |
| Cost Optimization | ⚠️ Partial | 3/5 |
| Operational Excellence | ✅ Compliant | 4/5 |
| Performance Efficiency | ⚠️ Partial | 3/5 |

**Overall:** ⚠️ Partial — 16/29 checks passed (~55%)

---

## Reliability

### ✅ Compliant
- Strict subnet separation (`/23` prefixes for master and worker)
- Service endpoints enabled for ACR on worker subnet
- Diagnostic settings to Log Analytics

### ❌ Gaps
- Hardcoded dummy service principal credentials (`placeholder-secret`) — will fail in production
- API server and Ingress profiles are `Public` (no private cluster)
- Static worker count (3) — no autoscaling

---

## Security

### ✅ Compliant
- Dedicated subnets for master and worker with `/23` prefixes
- Service endpoints for ACR on worker subnet
- Diagnostic settings to Log Analytics
- All 6 mandatory CAF tags present

### ❌ Gaps
- Hardcoded `placeholder-secret` credentials in variables — must be replaced before deployment
- API server is Public — accessible from the internet
- Ingress profile is Public — ingress exposed without WAF
- No private cluster configuration
- No NSG on master or worker subnets
- No Key Vault for service principal credential management

---

## Cost Optimization

### ✅ Compliant
- Standard_D8s_v3 worker VMs (appropriate for OpenShift workloads)
- Log Analytics on PerGB2018

### ❌ Gaps
- No `azurerm_consumption_budget_resource_group` — ARO is expensive (3+ VMs + control plane fee)
- No worker autoscaling (static 3 nodes)

---

## Operational Excellence

### ✅ Compliant
- Subnet sizing follows OpenShift minimum requirements
- Diagnostic settings on ARO cluster
- All 6 CAF tags present

### ❌ Gaps
- Placeholder credentials must be replaced before deployment
- No monitor alert for cluster health or node failures

---

## Performance Efficiency

### ✅ Compliant
- Standard_D8s_v3 provides adequate CPU/memory for OpenShift workers
- Separate `/23` subnets for master and worker traffic isolation

### ❌ Gaps
- No autoscaling (static node count)
- No machine pools for different workload tiers

---

## Remediation Plan

| Priority | Gap | Fix |
|---|---|---|
| Critical | Placeholder credentials | Replace `placeholder-secret` with Key Vault-referenced secret; add `azurerm_key_vault` + `azurerm_key_vault_secret` |
| High | Public API/Ingress | Set `api_server_profile { visibility = "Private" }` and `ingress_profile { visibility = "Private" }` |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` — ARO has significant infrastructure cost |
| Medium | No NSGs | Add `azurerm_network_security_group` for master and worker subnets |
| Low | No autoscaling | Document machine pool autoscaling via `oc` CLI post-deployment |

---

## Revision History

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~55% | Initial assessment. Hardcoded placeholder credentials are a critical blocker; public API server and ingress are security gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- The `placeholder-secret` must never be deployed — add a variable validation or replace with Key Vault reference before use.
- ARO private cluster requires DNS configuration — `api_server_profile { visibility = "Private" }` + private DNS zone for API FQDN.
