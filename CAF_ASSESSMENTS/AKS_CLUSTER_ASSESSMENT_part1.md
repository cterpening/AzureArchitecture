# AKS Cluster - CAF Cost Optimization Pillar Assessment

**Date**: 2026-05-08  
**Component**: Azure Kubernetes Service (AKS) Cluster  
**CAF Pillar**: Cost Optimization  
**Current Status**: 🟡 Partial Compliance - 3/10 checks passed (30%)

---

## Checklist Results

### ✅ Compliant
- [x] Cluster created in appropriate region (cost-conscious)
- [x] Standard networking tier selected
- [x] Resource tagging applied for cost allocation

### ❌ Not Implemented
- [ ] **Reserved Instances (RI)** - Paying on-demand rates only
- [ ] **Spot VMs** - No spot instances for non-critical workloads
- [ ] **Right-sizing analysis** - Default node size may be inefficient
- [ ] **Horizontal Pod Autoscaler (HPA)** - No auto-scaling configured
- [ ] **Pod Disruption Budgets (PDB)** - No availability constraints
- [ ] **Resource quotas** - No namespace-level limits
- [ ] **Cost monitoring** - No cost tracking per workload
- [ ] **Cluster autoscaler tuning** - Default settings not optimized

---

## Cost Analysis

### Current Configuration
**Cluster**: Standard tier, 3x Standard_D2s_v3 nodes (on-demand)

| Component | Count | Unit Cost | Monthly Cost |
|-----------|-------|-----------|---------------|
| Compute Nodes | 3 nodes | ~$87/node | $261/mo |
| **Total** | - | - | **$261/mo** |

### Optimized Configuration
**Cluster**: Same, but with RI + Spot + right-sizing

| Component | Savings | New Cost |
|-----------|---------|----------|
| 1-year Reserved Instances | -30% | $183/mo |
| Spot instances for non-critical | -35% additional | $119/mo |
| Right-sizing (D2→B4ms) | -15% | $101/mo |
| **Optimized Total** | **-61%** | **$101/mo** |

**Realistic Target** (RI + some Spot): **~$180/mo (30% savings)**

---

## Gaps Analysis

### 🔴 Critical Issues (High Priority)
1. **No Reserved Instances** - Cluster paying 100% on-demand rates
   - Impact: 30-40% cost waste
   - Fix: Purchase 1-year or 3-year RIs for predictable workloads

2. **No Spot Instances** - Missing 50-70% cost savings on fault-tolerant workloads
   - Impact: Significant waste on non-critical pods
   - Fix: Configure spot node pools for dev/test, fault-tolerant services

3. **No Right-Sizing** - May be over-provisioned
   - Impact: 10-20% waste on unnecessary resources
   - Fix: Analyze actual CPU/memory usage, downsize if possible

4. **No Autoscaling** - Manual cluster scaling
   - Impact: Either over-provisioned (waste) or under-provisioned (performance issues)
   - Fix: Enable Horizontal Pod Autoscaler (HPA) + Cluster Autoscaler

### 🟡 Important Issues (Medium Priority)
5. **No Cost Visibility** - Cannot track costs per workload/namespace
   - Impact: Cannot identify cost anomalies
   - Fix: Enable cost monitoring/tagging

6. **No Resource Quotas** - Workloads can consume unlimited resources
   - Impact: Cost overruns from runaway containers
   - Fix: Set namespace-level CPU/memory quotas

7. **No Pod Disruption Budgets** - Cluster autoscaler can't safely scale down
   - Impact: Cannot enable aggressive cost optimizations
   - Fix: Define PDBs for stateful services

8. **No Network Optimization** - May have unnecessary data transfer costs
   - Impact: Data egress charges
   - Fix: Implement network policies, zone affinity

---

## Remediation Plan

### Phase 1: Quick Wins (Week 1) - 25% Savings
- [ ] Analyze current node CPU/memory utilization
- [ ] Purchase 1-year Reserved Instances for baseline capacity
- [ ] Implement Horizontal Pod Autoscaler (HPA) for variable workloads
- [ ] Enable metrics collection for visibility

**Cost Impact**: ~$65/mo savings ($261 → $196)

### Phase 2: Advanced Optimization (Week 2-3) - Additional 15% Savings
- [ ] Configure spot node pool for non-critical workloads
- [ ] Right-size nodes based on utilization analysis
- [ ] Implement resource quotas per namespace
- [ ] Set up Pod Disruption Budgets
- [ ] Configure cluster autoscaler tuning parameters

**Cost Impact**: ~$30/mo additional savings ($196 → $166)

### Phase 3: Ongoing Optimization (Continuous) - Additional 10% Savings
- [ ] Monthly cost analysis and trend tracking
- [ ] Workload consolidation
- [ ] Reserved Instance discount optimization
- [ ] Network optimization

**Cost Impact**: ~$16/mo additional savings ($166 → $150)

**Final Target**: ~30% total savings ($261 → $180)

---

## Recommended Code Changes

### 1. Enable Horizontal Pod Autoscaler (HPA)

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
meta
  name: app-hpa
  namespace: default
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
      - type: Percent
        value: 50
        periodSeconds: 15
    scaleUp:
      stabilizationWindowSeconds: 0
      policies:
      - type: Percent
        value: 100
        periodSeconds: 15
      - type: Pods
        value: 4
        periodSeconds: 15
      selectPolicy: Max
```

### 2. Configure Spot Node Pool (Terraform)

```hcl
resource "azurerm_kubernetes_cluster_node_pool" "spot" {
  name                  = "spot"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = "Standard_D2s_v3"
  node_count            = 2
  priority              = "Spot"
  eviction_policy       = "Delete"
  spot_max_price        = 0.075  # USD per hour
  
  node_labels = {
    workload = "non-critical"
    cost     = "spot"
  }
  
  node_taints = [
    {
      key    = "spot"
      value  = "true"
      effect = "NoSchedule"
    }
  ]
}
```

### 3. Create Resource Quotas (YAML)

```yaml
apiVersion: v1
kind: ResourceQuota
meta
  name: compute-quota
  namespace: production
spec:
  hard:
    requests.cpu: "10"
    requests.memory: "20Gi"
    limits.cpu: "20"
    limits.memory: "40Gi"
    pods: "100"
  scopeSelector:
    matchExpressions:
    - operator: In
      scopeName: PriorityClass
      values: ["high", "medium"]
```

### 4. Pod Disruption Budgets (YAML)

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
meta
  name: app-pdb
  namespace: production
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: my-app
  unhealthyPodEvictionPolicy: AlwaysAllow
```

### 5. Cluster Autoscaler Tuning (Helm)

```bash
helm repo add autoscaler https://kubernetes.github.io/autoscaler
helm repo update

helm install autoscaler autoscaler/cluster-autoscaler \
  --namespace kube-system \
  --set autoDiscovery.clusterName=my-aks-cluster \
  --set awsRegion=eastus \
  --set extraArgs.scale-down-enabled=true \
  --set extraArgs.scale-down-delay-after-add=10m \
  --set extraArgs.scale-down-delay-after-delete=30s \
  --set extraArgs.scale-down-delay-after-failure=3m \
  --set extraArgs.scale-down-unneeded-time=5m
```

### 6. Cost Monitoring Query (KQL)

```kusto
AzureMetrics
| where ResourceProvider =~ 'Microsoft.ContainerService'
| where MetricName in ('Allocatable CPU cores', 'Allocatable Memory Bytes')
| extend NodeCount = iff(MetricName == 'Allocatable CPU cores', todouble(Maximum) / 2, 1)
| summarize 
    AvgCPU = avg(Average),
    AvgMemory = avg(Average),
    TimeGenerated = max(TimeGenerated)
  by ResourceGroup, Resource
| project ResourceGroup, Resource, 
    EstimatedMonthlyCost_OnDemand = (AvgCPU * 87) / 2,
    EstimatedMonthlyCost_RI = (AvgCPU * 87 * 0.7) / 2
```

---

## Environment-Specific Recommendations

### Development Cluster
```hcl
priority              = "Spot"
vm_size               = "Standard_B2s"  # Smaller, cheaper
auto_scaling_enabled = true
min_count            = 1  # Can scale to zero
max_count            = 3
```

### Production Cluster
```hcl
priority              = "Regular"
vm_size               = "Standard_D2s_v3"
auto_scaling_enabled = true
min_count            = 2  # HA baseline
max_count            = 10
# Add separate spot pool for non-critical workloads
```

---

## Risk Assessment Matrix

| Optimization | Cost Savings | Implementation Risk | Data Loss Risk | Effort |
|--------------|-------------|-------------------|-----------------|--------|
| Reserved Instances | High (30%) | Low | None | Low |
| Spot VMs | Very High (50%) | Medium | Low | Medium |
| Right-sizing | Medium (15%) | Low | None | Medium |
| HPA | Medium (20%) | Low | None | Low |
| Resource Quotas | Low (5%) | Medium | Possible | Low |
| Network Optimization | Low (5%) | Medium | None | High |

---

## Success Criteria

**Phase 1 Complete**: 
- [ ] HPA deployed and responding to load changes
- [ ] Reserved Instances purchased
- [ ] Baseline metrics showing 20-25% cost reduction
- [ ] No service disruptions

**Phase 2 Complete**:
- [ ] Spot node pool active with workloads running
- [ ] Resource quotas preventing runaway costs
- [ ] Nodes right-sized to utilization
- [ ] Additional 15% c