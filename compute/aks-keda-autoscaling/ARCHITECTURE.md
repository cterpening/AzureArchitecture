# Architecture Notes: AKS with KEDA Autoscaling

## Design Decisions

### KEDA as AKS Add-on

KEDA is enabled as a first-party AKS add-on (`workloadAutoScalerProfile.keda.enabled = true`) rather than a Helm-installed community deployment. The add-on is Microsoft-managed, receives security patches automatically, and integrates natively with Azure Managed Identity.

### Dual Node Pool Topology

| Pool | Purpose | Min | Max |
|---|---|---|---|
| `system` (3× `Standard_D4s_v3`) | kube-system, KEDA operator, CoreDNS | 3 | 9 |
| `workload` (`Standard_D4s_v3`) | KEDA-scaled application pods | **0** | 10 |

The workload pool uses `minCount = 0` so that during idle periods AKS Cluster Autoscaler deprovisions all nodes in the pool, eliminating VM cost entirely.

### Event Sources

Two KEDA scaler types are provisioned:

1. **Service Bus Queue scaler** — scales on `messageCount` (active messages in `workload-tasks` queue). Ideal for worker/consumer patterns.
2. **Azure Blob Storage scaler** — scales on blob count within the `tasks` container. Suitable for file-processing batch workloads.

### Identity and RBAC

```
AKS Kubelet Identity (MSI)
  ├── AcrPull          → Container Registry
  ├── SB Data Receiver → Service Bus Namespace
  └── Blob Data Reader → Storage Account

AKS KV CSI Identity (MSI)
  └── Key Vault Secrets User → Key Vault
```

No connection strings or secrets are passed to KEDA. The KEDA operator reads queue depth using Azure AD credentials supplied via the pod-managed identity / `TriggerAuthentication` resource.

### Networking

- `networkPlugin: azure` (CNI) — each pod receives a VNet IP, enabling direct pod-to-service communication and NSG enforcement.
- `loadBalancerSku: standard` — required for availability zone support.
- No private cluster configuration in this baseline; add `private_cluster_enabled = true` for production isolation.

## Scaling Behaviour

```
Queue empty          → KEDA sets replicas = 0
                       Cluster Autoscaler removes nodes (saves cost)

Message arrives      → KEDA sets replicas = 1
                       Cluster Autoscaler provisions node (~1–2 min cold start)
                       Pod processes message

Queue depth grows    → KEDA scales to ceil(depth / messageCount threshold)
                       Cluster Autoscaler adds nodes as needed

Queue drains         → KEDA scales to 0 after cooldownPeriod (default 300s)
```

**Warm-pool pattern**: For latency-sensitive workloads set `minReplicaCount: 1` in `ScaledObject` to keep one pod always running (avoids cold-start penalty), with `minCount: 1` on the node pool.

## Observability

- AKS control-plane logs (kube-apiserver, controller-manager, scheduler) → Log Analytics
- Service Bus `OperationalLogs` + `AllMetrics` → Log Analytics
- KEDA exposes Prometheus metrics on port 8080; scrape with Azure Monitor managed Prometheus or a Prometheus operator add-on.

## Security Hardening Checklist

- [ ] Enable private cluster and private endpoint for API server
- [ ] Add network policy (Calico or Azure NPM) to restrict pod-to-pod traffic
- [ ] Enable Microsoft Defender for Containers
- [ ] Apply node pool taint `workload=true:NoSchedule` to isolate workload pods
- [ ] Use KEDA `ClusterTriggerAuthentication` with workload identity binding
- [ ] Enable image signing and admission control (Ratify + Gatekeeper)

## Cost Optimisation

| Lever | Savings |
|---|---|
| Workload pool `minCount = 0` | 100% VM cost eliminated at idle |
| Spot instances on workload pool | Up to 90% VM cost reduction |
| KEDA polling interval tuning | Reduces unnecessary scale events |
| Container Registry Standard SKU | Sufficient for most teams; scale to Premium only when geo-replication needed |

## References

- [KEDA on AKS](https://learn.microsoft.com/en-us/azure/aks/keda-about)
- [KEDA scalers documentation](https://keda.sh/docs/latest/scalers/)
- [AKS Cluster Autoscaler](https://learn.microsoft.com/en-us/azure/aks/cluster-autoscaler)
- [Azure Workload Identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview)
