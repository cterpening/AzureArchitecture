# Architecture: Azure Kubernetes Fleet Manager

## Pattern Reference

- **Source**: [Azure Architecture Center — AKS Fleet Manager](https://learn.microsoft.com/en-us/azure/kubernetes-fleet/overview)
- **Category**: Compute / Multi-Cluster Kubernetes
- **Pattern ID**: #39

## Components

| Resource | Purpose | SKU |
|----------|---------|-----|
| AKS Fleet Manager | Hub cluster controlling member clusters | Standard |
| Fleet Members | Enrolled existing AKS clusters (0..n) | — |
| Log Analytics Workspace | Central audit log and metrics store | PerGB2018 |

## Multi-Cluster Architecture

```
Fleet Manager (Hub)
├── ClusterResourcePlacement CRD → distributes workloads to members
├── Fleet UpdateRun CRD → rolling cluster upgrades
└── Member Clusters (AKS)
     ├── Cluster-1 (region A)
     ├── Cluster-2 (region B)
     └── Cluster-n (region N)
```

## Fleet Manager Capabilities

| Feature | Description |
|---------|-------------|
| **Multi-cluster scheduling** | ClusterResourcePlacement distributes k8s resources to selected members |
| **Staged upgrades** | UpdateRun groups with wait conditions between stages |
| **Layer-4 load balancing** | Azure Traffic Manager / Front Door across member clusters |
| **Namespace propagation** | Replicate ConfigMaps/Secrets across fleet |

## Security Design

- **Hub cluster RBAC**: Fleet Admin, Fleet Reader built-in roles
- **Member enrollment**: Only clusters in the same AAD tenant can be enrolled
- **Network**: Hub cluster VNet can be peered with member VNets for internal traffic
- **Audit Logs**: kube-audit and kube-controller-manager forwarded to Log Analytics

## Observability

- Diagnostic settings ship `kube-audit` and `kube-controller-manager` logs to Log Analytics
- `AllMetrics` category captures fleet control-plane metrics
- Azure Monitor Container Insights should be enabled on each member cluster separately

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |

## Bicep Type Note

The `hubProfile` property triggers a BCP037 warning in current Bicep type definitions — the ARM type library is behind the live API. The ARM JSON compiles correctly and deploys successfully. This is a Bicep tooling tracking issue, not a deployment blocker.
