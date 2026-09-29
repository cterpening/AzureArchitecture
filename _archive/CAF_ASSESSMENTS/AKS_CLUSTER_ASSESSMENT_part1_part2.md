yment
resource clusterAutoscalerDeploy 'Microsoft.ContainerService/managedClusters/extensions@2023-06-01' = if (enableAutoScaling) {
  parent: aks
  name: 'cluster-autoscaler'
  properties: {
    type: 'HelmOperatorV2'
    autoUpgradeMinorVersion: true
    configuration: {
      // Tuned for production
      'scan-interval': '10s'
      'scale-down-enabled': 'true'
      'scale-down-unneeded-time': '10m'
      'skip-nodes-with-local-storage': 'false'
    }
  }
}
```

### 5. Add Monitor Alerts

```bicep
param alertRecipientEmails array = []

resource metricsAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = [
  for metric in ['cpu_percent', 'memory_percent', 'node_count']:
  {
    name: 'aks-${clusterName}-${metric}-high'
    location: 'global'
    tags: tags
    properties: {
      description: 'Alert when ${metric} exceeds threshold'
      scopes: [aks.id]
      severity: 2
      enabled: true
      evaluationFrequency: 'PT5M'
      windowSize: 'PT15M'
      criteria: {
        'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
        allOf: [
          {
            name: metric
            metricName: metric
            operator: 'GreaterThan'
            threshold: metric == 'cpu_percent' ? 80 : metric == 'memory_percent' ? 85 : 100
          }
        ]
      }
      actions: [
        {
          actionGroupId: actionGroup.id
        }
      ]
    }
  }
]
```

---

## Testing & Validation

### Verify Cost Optimization
```bash
# Check node pool configuration
az aks nodepool show -g rg-aks -n user --cluster-name aks-cluster --query priority
# Expected: Spot

# Check estimated savings
az aks nodepool show -g rg-aks -n user --cluster-name aks-cluster --query '{VM: vmSize, Priority: priority, MaxPrice: spotMaxPrice}'
```

### Verify Pod Security Standards
```bash
# Check PSS audit log
kubectl logs -n kube-system -l app=azure-policy

# Should show PSS violations being logged
```

### Verify Network Policies
```bash
# Get all network policies
kubectl get networkpolicies -A

# Test: Try to curl from one pod to another
kubectl exec -it pod1 -- curl http://pod2:8080
# Should be denied based on network policy
```

---

## CAF Compliance Roadmap

**Phase 1 (CRITICAL - Week 1)**
1. [ ] Enable spot instances (cost savings: $3-5K/month)
2. [ ] Add Pod Security Standards enforcement (security)
3. [ ] Configure cluster autoscaler tuning (reliability)
4. [ ] Add cost allocation tags (governance)

**Phase 2 (IMPORTANT - Week 2)**
5. [ ] Deploy backup solution (Velero)
6. [ ] Configure pod disruption budgets
7. [ ] Deploy ingress controller (nginx-ingress)
8. [ ] Add monitoring alerts

**Phase 3 (ROADMAP)**
9. [ ] Multi-region failover setup
10. [ ] Service mesh implementation (Istio)
11. [ ] Advanced threat protection
12. [ ] Cost governance (Azure Cost Management integration)

---

## Summary

**Current Status**: 🟡 Partial Compliance (6/12)  
**Target Status**: ✅ Full Compliance (12/12)  
**Estimated Effort**: 3-5 days  
**Cost Savings Potential**: $3,000-$5,000/month  
**Production Readiness**: PARTIAL (functional but not optimized)

**Key Takeaway**: The AKS baseline has strong operational features but lacks cost optimization and advanced reliability patterns. Enabling spot instances alone could save $3-5K/month while improving cluster resilience through better resource governance.
