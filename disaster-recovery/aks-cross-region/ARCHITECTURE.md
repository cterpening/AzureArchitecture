# Architecture Notes — Cross-Region AKS Disaster Recovery

## Design Decisions

### Active-Passive vs Active-Active
This pattern uses **active-passive** (pilot-light) topology:
- **Active-active** (see `reliability/mission-critical-web/`) is more complex: requires stateful conflict resolution, higher cost (2x running compute), and consistent deployment to both regions
- **Active-passive** simplifies DR: secondary cluster exists and is healthy, but not serving traffic unless primary fails
- Secondary cluster can run at reduced node count (`node_count = 1`) for cost savings, scaling out during failover

### ACR Geo-Replication
Container images are replicated to both regions so:
- Pods in the secondary cluster can pull images without cross-region latency at DR time
- No dependency on primary region's ACR during failover
- ACR Premium SKU required for geo-replication

### Traffic Manager Priority Routing
Priority routing configured with:
- Primary cluster at priority 1 (receives all traffic when healthy)
- Secondary cluster at priority 2 (receives traffic only when primary fails health probes)
- TTL 30s — applications experience up to 30s DNS caching delay during failover

### Zone-Redundancy on Both Clusters
Each cluster spreads nodes across all 3 availability zones in its region. This means:
- A single AZ failure within a region does NOT trigger a cross-region failover
- Only a full regional failure triggers Traffic Manager to route to the secondary

### Private blue-green release

The primary cluster hosts blue and the secondary hosts green. Operators can pin their Kubernetes control-plane and system-pool versions independently. The optional release CNAME in a linked private DNS zone points to one of two internal ingress hostnames. Each cluster serves the stable hostname and its own target hostname. Before a switch, the release gate exercises both TLS names on the candidate and verifies the application release identifier. Rollback selects the retained cluster using the same check. The public Traffic Manager profile keeps its regional health probes and priorities. [Deployment and rollback runbook](BLUE_GREEN.md)

```mermaid
flowchart LR
  client[Private client] --> alias[Stable private DNS alias]
  alias -->|When blue is selected| blue[Primary ingress and blue AKS]
  alias -->|When green is selected| green[Secondary ingress and green AKS]
  runner[Release gate] -->|Verify health and release| blue
  runner -->|Verify health and release| green
```

## RTO / RPO Targets

| Scenario | RTO | RPO | Notes |
|---------|-----|-----|-------|
| AZ failure (single zone) | ~0 (AKS heals) | 0 | Zone redundancy within cluster |
| Regional failure (passive secondary) | 5–15 min | Stateless | TTL + pod startup + TM propagation |
| Regional failure (pre-warmed secondary) | 2–5 min | Stateless | |

## State and Data Considerations

This pattern covers the **compute** layer only. For stateful workloads, pair with:
- Cosmos DB: `reliability/mission-critical-web/` (multi-region write) or `disaster-recovery/aks-cross-region/` (failover)
- Azure SQL: `disaster-recovery/sql-auto-failover/` (auto-failover group)
- Persistent Volumes: Azure NetApp Files cross-region replication

## Known Gaps (sandbox vs production)

1. No GitOps for secondary cluster — workloads must be deployed to secondary via Flux/ArgoCD with same manifests
2. No AKS workload identity OIDC federation — required for pod-level MSI access to Azure services
3. No Private Endpoints — production should use AKS Private Cluster + Private ACR endpoint
4. Secondary node count same as primary — production may reduce secondary to 1 node (scale-out at failover)
5. No persistent volume replication — stateful workloads need additional storage DR strategy

## References

- [AKS multi-region deployment](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/aks-multi-region)
- [AKS best practices for business continuity](https://learn.microsoft.com/en-us/azure/aks/operator-best-practices-multi-region)
- [ACR geo-replication](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-geo-replication)
