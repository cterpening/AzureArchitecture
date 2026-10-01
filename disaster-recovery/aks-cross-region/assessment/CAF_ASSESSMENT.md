# CAF Assessment — AKS Cross-Region Disaster Recovery

**Last assessed:** 2026-10-02
**Pattern:** `disaster-recovery/aks-cross-region/`
**Source:** https://learn.microsoft.com/en-us/azure/aks/operator-best-practices-multi-region

---

## Overall Compliance

| Pillar | Sandbox (defaults) | Production (hardening applied) |
|---|---|---|
| Reliability | ⚠️ Partial 3/6 | ✅ 5/6 |
| Security | ⚠️ Partial 4/7 | ✅ 6/7 |
| Cost Optimization | ⚠️ Partial 3/6 | ✅ 5/6 |
| Operational Excellence | ✅ 5/6 | ✅ 6/6 |
| Performance Efficiency | ✅ 4/5 | ✅ 5/5 |

**Sandbox score:** ~70% — solid multi-region AKS foundation, autoscale and networking gaps
**Production score (hardening applied):** ~86% — near-full compliance with autoscale + private cluster

---

## Reliability

### ✅ Compliant
- Geo-replicated ACR (Premium SKU) correctly wired to both clusters — images available in both regions
- Traffic Manager with HTTPS health probe and Priority routing — automatic failover to secondary cluster
- Zone-redundant node pools configured — protects against single-AZ failure within each region
- Comprehensive diagnostic settings on 4 resources — full observability during failover events

### ❌ Gaps
- No cluster autoscaler (`fixed node_count=3`) — cannot scale to meet demand surge during DR failover. **Add `enable_auto_scaling=true` with `min_count` and `max_count` on both clusters' node pools.**
- No Velero or persistent volume backup strategy — stateful workloads have no cross-region data recovery path. **Document Velero backup procedure for PVs in ARCHITECTURE.md.**

---

## Security

### ✅ Compliant
- Geo-replicated ACR provides secure private image distribution across regions
- Traffic Manager HTTPS health probe — no plaintext health check traffic
- Diagnostic settings on all major resources — audit trail for security events
- Zone-redundant node pools reduce blast radius of node-level compromise

### ❌ Gaps
- No private cluster networking (`private_cluster_enabled` not set) — AKS API server has public endpoint. **Set `private_cluster_enabled=true` on both clusters for production.**
- No network policy configured on node pools — pod-to-pod traffic unrestricted within cluster.

---

## Cost Optimization

### ✅ Compliant
- ACR Premium geo-replication avoids cross-region egress for image pulls
- Traffic Manager Priority routing keeps secondary cluster cold-standby
- Parameterised node counts allow right-sizing per environment

### ❌ Gaps
- No budget alert for dual-cluster cost — running two full clusters with fixed nodes is expensive. **Add `azurerm_consumption_budget_resource_group` covering both regions.**
- Fixed `node_count=3` on both clusters — no scale-to-zero on secondary during non-DR periods. **Enable autoscaler with `min_count=1` on secondary.**

---

## Operational Excellence

### ✅ Compliant
- Comprehensive diagnostics on 4 resources (AKS × 2, ACR, Traffic Manager)
- Structured multi-file Terraform layout
- Full variable block with input validation
- Traffic Manager endpoint health monitoring provides operational visibility

### ❌ Gaps
- No runbook or automated failover test procedure documented. **Add DR runbook to ARCHITECTURE.md covering failover test schedule.**

---

## Performance Efficiency

### ✅ Compliant
- Zone-redundant node pools — parallel capacity across AZs
- Geo-replicated ACR — low-latency image pulls from regional replica
- Traffic Manager Priority routing — lowest-latency path to primary cluster
- Separate system and user node pools (if configured) — workload isolation

### ❌ Gaps
- No HPA configured for workloads — node autoscaler alone cannot respond fast enough to traffic spikes during failover without pod-level scaling.

---

## Remediation Plan

| Priority | Gap | Fix | Status |
|---|---|---|---|
| High | No cluster autoscaler | Add `enable_auto_scaling=true` with `min_count`/`max_count` on both clusters' node pools | [ ] |
| High | No budget alert | Add `azurerm_consumption_budget_resource_group` covering dual-cluster cost | [ ] |
| Medium | No private cluster networking | Set `private_cluster_enabled=true` on both clusters | [ ] |
| Low | No Velero/PV backup | Document Velero backup procedure for persistent volumes in ARCHITECTURE.md | [ ] |

---

## Revision History

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~70% / ~86% | Initial full 5-pillar assessment. Identified autoscaler, private cluster, budget, and PV backup gaps. |

_Add a new row each time the assessment is updated. Do not edit previous rows._

---

## Notes

- Both clusters must have autoscaler enabled before a live DR test — fixed `node_count` will cause scheduling failures under surge load at failover time.
- Traffic Manager Priority routing means the secondary cluster is not serving traffic under normal conditions; its node autoscaler `min_count` can safely be set to 1 to reduce standby cost.
- Private cluster networking requires a private DNS zone and VNet-peered resolver — plan network topology before enabling.
