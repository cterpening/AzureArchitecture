ria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Max Nodes Reached'
          metricName: 'agent_nodes_total_count'
          operator: 'GreaterThanOrEqual'
          threshold: userNodeCountMax
          timeAggregation: 'Average'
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
```

---

## Deployment Guide

### Deploy CAF-Optimized AKS

```bash
az deployment group create \
  --resource-group rg-aks-prod \
  --template-file compute/aks-baseline/bicep/main.bicep \
  --parameters \
    clusterName="aks-prod-eastus" \
    environment="prod" \
    kubernetesVersion="1.27" \
    dnsPrefix="aks-prod" \
    systemNodeCount=3 \
    userNodeCountMin=3 \
    userNodeCountMax=20 \
    enableAutoScaling=true \
    enableSpotInstances=true \
    spotMaxPrice="0.10" \
    enableScaleDown=true \
    costCenter="ENGINEERING" \
    ownerTeam="Platform" \
    enableBackup=true \
    backupRetentionDays=30 \
    enforcePodSecurityStandards=true \
    podSecurityLevel="restricted" \
    enableAlerts=true \
    alertEmails="[\"platform-team@company.com\"]"
```

### Post-Deployment Configuration

```bash
#!/bin/bash
# 1. Get credentials
az aks get-credentials -g rg-aks-prod -n aks-prod-eastus

# 2. Deploy Velero backup solution
./deploy-velero.sh

# 3. Deploy network policies
kubectl apply -f network-policies.yaml

# 4. Deploy ingress controller
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace

# 5. Verify pod security standards
kubectl get psp
kubectl get clusterpolicies

# 6. Test spot instance failover
echo "Cluster should now have:"
echo "- User pool running on spot instances"
echo "- Backup solution enabled"
echo "- Network policies enforced"
echo "- Pod security standards enforced"
echo "- Monitoring alerts configured"
```

---

## Cost Analysis

### Before Optimization (Monthly)
- 3 system nodes (D4s_v3): 3 × $0.34/hour × 730 = $745
- 3-10 user nodes (D4s_v3): 6 × $0.34/hour × 730 = $1,490
- Total: ~$2,235/month

### After Optimization (Monthly)
- 3 system nodes (D4s_v3): 3 × $0.34/hour × 730 = $745
- 6 user nodes on spot (D4s_v3): 6 × $0.10/hour × 730 = $438
- Total: ~$1,183/month

**Monthly Savings**: $1,052 (47% reduction)
**Annual Savings**: $12,624

---

## Compliance Verification

```bash
# Verify spot instances
az aks nodepool show -g rg-aks-prod -s user-spot --cluster-name aks-prod-eastus \
  --query '{Priority: priority, MaxPrice: spotMaxPrice}'

# Verify pod security policy
kubectl get clusterpolicies | grep pod-security

# Verify network policies
kubectl get networkpolicies -A

# Verify backup schedule
velero schedule get
velero backup get

# Verify monitoring alerts
az monitor metrics alert list -g rg-aks-prod -o table
```

---

## Summary

**Current State**: 🟡 Partial (6/12)  
**Target State**: ✅ Full Compliance (12/12)  
**Effort**: 3-5 days  
**Cost Savings**: $1,052/month ($12,624/year)  
**Risk Reduction**: HIGH (improved reliability + backup + security)

**Next Steps**:
1. Deploy optimized AKS with spot instances
2. Configure Velero backup solution
3. Enforce pod security standards
4. Deploy monitoring alerts
5. Validate cost savings in Azure Cost Management
