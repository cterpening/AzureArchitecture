# Architecture Notes — Mission-Critical Baseline (Web Tier)

## Design Decisions

### Active-Active vs Active-Passive
This pattern implements **active-active** multi-region deployment:
- Both regions serve live traffic simultaneously
- Front Door routes based on health probes (lowest latency to healthy origin)
- Cosmos DB multi-region writes enable local writes from both regions
- RTO near-zero; RPO limited by BoundedStaleness window (10s)

Active-passive (failover) would be simpler but introduces RPO/RTO for the passive region.

### Azure Front Door Premium
Premium SKU selected for:
- Private Link connectivity to AKS ingress controllers (no public IPs on origins)
- WAF with managed rule sets (OWASP, BotProtection)
- Enhanced analytics and diagnostics
- DDoS protection at the edge

### AKS with Availability Zones
Each AKS cluster spreads system node pool across all 3 AZs (`zones = ["1", "2", "3"]`). This ensures:
- Single AZ failure does not impact cluster availability
- Node pool auto-repair across zones
- Zone-redundant Azure Standard Load Balancer

### Cosmos DB Active-Active
BoundedStaleness consistency chosen over Session/Eventual for active-active because:
- Guarantees ordered reads globally (no stale reads beyond the staleness window)
- Supports conflict resolution with last-writer-wins or custom merge procedures
- Compatible with multi-region write operations

## Reliability Targets

| SLO | Target | Mechanism |
|-----|--------|-----------|
| Availability | 99.99% | Multi-region active-active |
| RTO | < 1 min | Front Door automatic failover |
| RPO | < 10 sec | Cosmos DB BoundedStaleness |
| Blast radius | Single region | Zone-redundant in each region |

## Security Considerations

- User-assigned MSI (not system-assigned) for AKS: supports cross-resource RBAC assignments
- Front Door WAF in `Prevention` mode in production (sandbox: `Detection`)
- Private Link from Front Door to AKS ingress recommended in production
- No public IPs on AKS node pools in production — use managed ingress with private Front Door origins

## Known Gaps (sandbox vs production)

1. No Front Door origins/routes/endpoints defined — requires separate configuration via AzureRM CDN resources
2. AKS workload identity not configured — production requires OIDC issuer + federated credentials
3. No node pool auto-scaler — add `auto_scaler_profile` in production
4. No PodDisruptionBudgets — defined at application deployment layer, not IaC
5. No Azure Monitor workbook — see `devops/azure-monitor-baseline/` pattern

## References

- [Mission-critical baseline with AKS](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks-mission-critical/mission-critical-intro)
- [Azure Well-Architected Framework: Reliability](https://learn.microsoft.com/en-us/azure/well-architected/reliability/)
- [Cosmos DB consistency levels](https://learn.microsoft.com/en-us/azure/cosmos-db/consistency-levels)
- [Front Door Premium features](https://learn.microsoft.com/en-us/azure/frontdoor/standard-premium/tier-comparison)
