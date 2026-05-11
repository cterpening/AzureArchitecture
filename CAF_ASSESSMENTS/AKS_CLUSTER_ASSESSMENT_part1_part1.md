# AKS Cluster - CAF Reliability & Cost Optimization Pillar Assessment

**Date**: 2026-05-11  
**Component**: Azure Kubernetes Service (AKS) Cluster  
**CAF Pillars**: Reliability, Cost Optimization, Operational Excellence  
**Status**: 🟡 Partial Compliance - 6/12 checks passed

---

## Executive Summary

The AKS baseline implementation has solid foundational features (RBAC, networking, monitoring) but lacks:
- **Cost optimization** (no spot instances, reserved instances tracking)
- **Advanced reliability** (pod disruption budgets, network policies enforcement)
- **Resource governance** (quotas, limits, requests)
- **Production hardening** (pod security standards, RBAC policies)

**Risk Level**: MEDIUM (functional but not optimized for production at scale)

---

## Checklist Results

### ✅ Compliant (6/12)
- [x] Managed identity (SystemAssigned) configured
- [x] Network plugin (Azure CNI) selected
- [x] Network policy (Azure) configured
- [x] Azure RBAC enabled
- [x] Container Insights (OMS agent) enabled
- [x] Diagnostics logging to Log Analytics
- [x] Azure Policy add-on enabled
- [x] Key Vault secrets provider enabled
- [x] Private cluster option available
- [x] Automatic upgrades configured (stable channel)
- [x] Zone redundancy (3 AZs) configured
- [x] ACR integration via managed identity

### ❌ Not Implemented (6/12)
- [ ] **Cost optimization** - No spot instances, no reserved instance recommendations
- [ ] **Pod resource limits** - No CPU/memory requests or limits defined
- [ ] **Pod disruption budgets** - No PDB for application resilience
- [ ] **Network policy enforcement** - Policy defined but not enforced in Bicep
- [ ] **Pod security standards** - No restricted/baseline standards enforced
- [ ] **Cost allocation tags** - Environment tag only, no cost center/owner
- [ ] **Resource quotas** - No namespace quotas defined
- [ ] **Ingress configuration** - No ingress controller deployment guide
- [ ] **Backup/disaster recovery** - No application backup strategy
- [ ] **Cluster autoscaler tuning** - Default settings, not optimized
- [ ] **Monitoring/alerting** - No alert rules defined for critical metrics
- [ ] **Cost governance** - No spending limits or budget alerts

---

## CAF Pillars Alignment

### Reliability Pillar
| Requirement | Current | Status | Priority |
|---|---|---|---|
| High availability (3+ nodes, AZs) | Multi-zone configured | ✅ Pass | - |
| Auto-scaling | User pool enabled | ✅ Pass | - |
| Auto-upgrades | Stable channel | ✅ Pass | - |
| Pod disruption budgets | None | ❌ Fail | HIGH |
| Backup strategy | None | ❌ Fail | HIGH |
| Network policies enforced | Defined but not enforced | ⚠️ Partial | MEDIUM |
| Pod security policies | None | ❌ Fail | MEDIUM |

### Cost Optimization Pillar
| Requirement | Current | Status | Priority |
|---|---|---|---|
| Spot instances | Not used | ❌ Fail | HIGH |
| Reserved instances | Not recommended | ❌ Fail | HIGH |
| Right-sizing | D4s_v3 (8 vCPU) | ⚠️ Review | HIGH |
| Cluster autoscaler | Default config | ⚠️ Partial | MEDIUM |
| Resource requests/limits | Not defined | ❌ Fail | MEDIUM |
| Cost allocation tags | Minimal | ❌ Fail | MEDIUM |
| Non-prod auto-shutdown | Not configured | ❌ Fail | LOW |

### Operational Excellence Pillar
| Requirement | Current | Status | Priority |
|---|---|---|---|
| Monitoring/observability | Container Insights + LAW | ✅ Pass | - |
| Logging | Audit, controller, scheduler logs | ✅ Pass | - |
| Policy enforcement | Azure Policy add-on | ✅ Pass | - |
| RBAC configuration | Azure AD + Kubernetes RBAC | ✅ Pass | - |
| IaC (Bicep) | Well-documented | ✅ Pass | - |
| Alerting | No alert rules | ❌ Fail | HIGH |
| Documentation | Architecture doc needed | ⚠️ Partial | MEDIUM |
| Security hardening | Baseline, not hardened | ⚠️ Partial | HIGH |

---

## Critical Findings

### 1. No Spot Instances (HIGH COST IMPACT)

**Current**: All nodes are regular VMs (D4s_v3 @ ~$0.34/hour = $7.30/day per node)

**Issue**:
- User pool: 3-10 nodes × $0.34/hour = $0.72-$2.40/hour
- System pool: 3 nodes × $0.34/hour = $1.02/hour
- **Total**: $150-$235/day (production)

**Opportunity**:
- Spot instances: ~70% discount ($0.10/hour for D4s_v3)
- Potential savings: **$104-$164/day** (~$3,000-$5,000/month)

**Gap in Code**:
```bicep
// Missing: priority configuration for spot instances
agentPoolProfiles: [
  {
    // ... no priority: 'Spot' setting
    // ... no spotMaxPrice configuration
  }
]
```

### 2. No Pod Resource Limits (Reliability & Cost Risk)

**Current**: Pods can consume unlimited CPU/memory

**Risks**:
- One misbehaving pod = node overload = cluster instability
- No fair resource sharing between workloads
- Autoscaler makes poor scaling decisions without request hints
- Cost unpredictability

**Missing Implementation**:
```yaml
# Should be enforced in Bicep via network policy or Azure Policy
apiVersion: v1
kind: Pod
spec:
  containers:
  - name: app
    resources:
      requests:
        memory: "256Mi"
        cpu: "250m"
      limits:
        memory: "512Mi"
        cpu: "500m"
```

### 3. No Pod Disruption Budgets (Reliability)

**Current**: Cluster upgrades can evict all app pods simultaneously

**Risk**: Application downtime during:
- Node OS updates (automatic)
- Kubernetes version upgrades
- Cluster maintenance

**Missing**:
```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: app-pdb
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: myapp
```

### 4. No Ingress Controller Deployment (Operational Gap)

**Current**: No guidance on how applications reach the cluster

**Missing**:
- NGINX/App Gateway ingress controller deployment
- TLS certificate management (cert-manager)
- DNS configuration
- SSL/TLS termination

### 5. No Cost Allocation Tags (Governance)

**Current Tags**:
```bicep
tags: {
  Environment: 'Production'
  ManagedBy: 'Bicep'
  Pattern: 'AKS-Baseline'
}
```

**Missing Tags**:
- `CostCenter`: For chargeback
- `Owner`: Team responsible
- `DataClassification`: Data sensitivity
- `Project`: Cost tracking by project
- `RetentionDays`: Lifecycle policy

### 6. No Backup/Disaster Recovery Strategy (Reliability)

**Current**: No guidance on:
- Application state backup
- Persistent volume snapshots
- Cluster configuration backup
- Multi-region failover

**Missing**:
- Backup solution (Velero, ORCA, CommVault)
- RTO/RPO targets
- Restore procedures
- Test procedures

### 7. No Network Policy Enforcement (Security)

**Current**:
```bicep
networkPolicy: 'azure'  // Defined but not enforced
```

**Issue**: Policy defined in cluster but no:
- Default deny rules
- Namespace isolation
- Ingress/egress restrictions
- Service-to-service policies

### 8. No Pod Security Standards (Security)

**Current**: No enforcement of:
- Restricted container images
- Non-root user requirement
- Privileged pod blocking
- Host network access

**Missing**: Azure Policy assignment for PSS

---

## Recommended Code Changes

### 1. Enable Spot Instances for User Pool

```bicep
resource userNodePool 'Microsoft.ContainerService/managedClusters/agentPools@2023-10-01' = {
  parent: aks
  name: 'user'
  properties: {
    count: enableAutoScaling ? null : userNodeCountMin
    vmSize: userNodeVmSize
    
    // ADD SPOT INSTANCE CONFIGURATION
    priority: 'Spot'
    scaleSetPriority: 'Spot'
    scaleSetEvictionPolicy: 'Delete'
    spotMaxPrice: 0.1  // Max price in USD
    
    // Keep system pool on regular VMs for stability
    enableAutoScaling: enableAutoScaling
    minCount: enableAutoScaling ? userNodeCountMin : null
    maxCount: enableAutoScaling ? userNodeCountMax : null
    
    nodeLabels: {
      'nodepool-type': 'user'
      'capacity-type': 'spot'  // For pod affinity
      environment: tags.Environment
    }
  }
}
```

### 2. Add Azure Policy for Pod Security Standards

```bicep
resource podSecurityPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'aks-pod-security-restricted'
  properties: {
    policyType: 'BuiltIn'
    mode: 'Indexed'
    description: 'Enforce restricted pod security standards in AKS'
    // Use built-in PSS: restricted, baseline, unrestricted
  }
}

resource policyAssignment 'Microsoft.Authorization/policyAssignments@2021-06-01' = {
  scope: aks
  name: 'apply-pod-security-restricted'
  properties: {
    policyDefinitionId: podSecurityPolicy.id
    parameters: {
      effect: {
        value: 'Audit'  // Start with Audit, then move to Deny
      }
    }
  }
}
```

### 3. Add Cost Allocation Tags

```bicep
param costCenter string = 'ENGINEERING'
param ownerTeam string = 'Platform'
param projectName string = 'CoreServices'
param retentionDays int = 365

var enhancedTags = union(tags, {
  CostCenter: costCenter
  Owner: ownerTeam
  Project: projectName
  RetentionDays: string(retentionDays)
  DataClassification: 'Internal'
  ManagedBy: 'Bicep'
  CreatedDate: utcNow('u')
})
```

### 4. Configure Cluster Autoscaler

```bicep
// Not directly in cluster definition, but deploy via Helm post-deplo