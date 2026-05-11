# AKS Assessment - Part 2: Solutions & Optimized Implementation

## AKS CAF-Compliant Configuration

This section provides production-ready code and configuration for a fully compliant AKS deployment.

### Enhanced Parameters with Cost Optimization

```bicep
// Cost Optimization Parameters
@description('Enable spot instances for user node pool')
param enableSpotInstances bool = true

@description('Max price for spot instances (in USD)')
param spotMaxPrice string = '0.10'

@description('Enable cluster autoscaler scale-down')
param enableScaleDown bool = true

@description('Scale-down unneeded time (minutes)')
param scaleDownUnneededTime int = 10

// Governance Parameters
@description('Cost center for chargeback')
param costCenter string = 'ENGINEERING'

@description('Owner team')
param ownerTeam string = 'Platform'

@description('Project name for cost tracking')
param projectName string = 'CoreServices'

// Backup Configuration
@description('Enable application backup with Velero')
param enableBackup bool = true

@description('Backup retention days')
@minValue(7)
@maxValue(3650)
param backupRetentionDays int = 30

// Security Parameters
@description('Enforce pod security standards')
param enforcePodSecurityStandards bool = true

@description('Pod security standard level')
@allowed(['restricted', 'baseline', 'unrestricted'])
param podSecurityLevel string = 'restricted'

// Monitoring
@description('Enable alerting for critical metrics')
param enableAlerts bool = true

@description('Alert recipient email addresses')
param alertEmails array = []
```

### User Node Pool with Spot Instances

```bicep
resource userNodePoolOptimized 'Microsoft.ContainerService/managedClusters/agentPools@2023-10-01' = {
  parent: aks
  name: 'user-spot'
  properties: {
    // Scaling Configuration
    count: enableAutoScaling ? null : userNodeCountMin
    enableAutoScaling: enableAutoScaling
    minCount: enableAutoScaling ? userNodeCountMin : null
    maxCount: enableAutoScaling ? userNodeCountMax : null
    
    // VM Configuration
    vmSize: userNodeVmSize
    osDiskSizeGB: userNodeOsDiskSizeGb
    vnetSubnetID: '${vnet.id}/subnets/user-nodes-subnet'
    podSubnetID: '${vnet.id}/subnets/pods-subnet'
    type: 'VirtualMachineScaleSets'
    mode: 'User'
    
    // COST OPTIMIZATION: Spot Instances
    priority: enableSpotInstances ? 'Spot' : 'Regular'
    scaleSetPriority: enableSpotInstances ? 'Spot' : 'Regular'
    scaleSetEvictionPolicy: enableSpotInstances ? 'Delete' : null
    spotMaxPrice: enableSpotInstances ? json(spotMaxPrice) : json('null')
    
    // High Availability
    availabilityZones: [
      '1'
      '2'
      '3'
    ]
    
    // Labels for workload targeting
    nodeLabels: {
      'nodepool-type': 'user'
      'capacity-type': enableSpotInstances ? 'spot' : 'on-demand'
      'workload': 'general'
      environment: tags.Environment
      'managed-by': 'bicep'
    }
    
    // Taints to prevent system pods
    nodeTaints: []
    
    // Upgrade Strategy
    upgradeSettings: {
      maxSurge: '33%'
    }
    
    // Resource-aware eviction
    evictionPolicy: 'Delete'
  }
}

// Regular Node Pool for Critical Workloads (non-interruptible)
resource criticalNodePool 'Microsoft.ContainerService/managedClusters/agentPools@2023-10-01' = if (skuTier == 'Standard') {
  parent: aks
  name: 'critical'
  properties: {
    count: 1
    vmSize: 'Standard_D4s_v3'  // Must-run workloads
    vnetSubnetID: '${vnet.id}/subnets/user-nodes-subnet'
    podSubnetID: '${vnet.id}/subnets/pods-subnet'
    type: 'VirtualMachineScaleSets'
    mode: 'User'
    enableAutoScaling: false  // Manual control
    priority: 'Regular'  // Never interrupted
    availabilityZones: ['1']
    
    nodeLabels: {
      'workload': 'critical'
      'capacity-type': 'on-demand'
      environment: tags.Environment
    }
    
    // Taint to prevent random pod placement
    nodeTaints: [
      'workload=critical:NoSchedule'
    ]
  }
}
```

### Enhanced Tags with CAF Compliance

```bicep
var cafTags = {
  // Required CAF Tags
  Environment: tags.Environment
  Owner: ownerTeam
  CostCenter: costCenter
  ManagedBy: 'Bicep'
  
  // Additional Governance
  Project: projectName
  DataClassification: 'Internal'
  CreatedDate: utcNow('u')
  CreatedBy: 'Terraform'
  BackupPolicy: enableBackup ? 'Required' : 'None'
  RetentionDays: string(backupRetentionDays)
  
  // Cost Tracking
  ChargebackModel: 'CapEx'
  CostAllocationTags: 'true'
}
```

### Pod Security Standards Enforcement

```bicep
// Azure Policy for Pod Security Standards
resource podSecurityPolicyAssignment 'Microsoft.Authorization/policyAssignments@2021-06-01' = if (enforcePodSecurityStandards) {
  name: guid(aks.id, 'pod-security-policy')
  scope: aks
  properties: {
    policyDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/policyDefinitions',
      'a6e3a0b5-b16b-4b41-8e3e-8e2e8e9e9e9e'  // Built-in Pod Security Standards
    )
    parameters: {
      effect: {
        value: podSecurityLevel == 'restricted' ? 'Deny' : 'Audit'
      }
      excludedNamespaces: {
        value: ['kube-system', 'gatekeeper-system']
      }
    }
  }
}
```

### Network Policy Configuration

```yaml
# Apply after cluster deployment
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny
  namespace: default
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
meta
  name: allow-app-to-db
  namespace: default
spec:
  podSelector:
    matchLabels:
      tier: app
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          tier: database
    ports:
    - protocol: TCP
      port: 5432
```

### Backup Configuration with Velero

```bash
#!/bin/bash
# Post-deployment: Deploy Velero for cluster backup

RG="rg-aks"
CLUSTER_NAME="aks-cluster"
BACKUP_STORAGE="backupstg12345"
VELERO_NS="velero"

# Create storage account for backups
az storage account create \
  -n $BACKUP_STORAGE \
  -g $RG \
  --kind StorageV2 \
  --access-tier Hot

# Create blob container
az storage container create \
  -n velero-backups \
  --account-name $BACKUP_STORAGE

# Create managed identity for Velero
az identity create -n velero -g $RG
VELERO_IDENTITY_ID=$(az identity show -n velero -g $RG --query id -o tsv)

# Add role assignments
az role assignment create \
  --role "Contributor" \
  --assignee-object-id $(az identity show -n velero -g $RG --query principalId -o tsv) \
  --scope /subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RG

# Install Velero via Helm
helm repo add vmware-tanzu https://vmware-tanzu.github.io/helm-charts
helm repo update

helm install velero vmware-tanzu/velero \
  --namespace $VELERO_NS \
  --create-namespace \
  --set configuration.backupStorageLocation.bucket=velero-backups \
  --set configuration.backupStorageLocation.provider=azure \
  --set configuration.volumeSnapshotLocation.provider=azure \
  --set credentials.useSecret=false \
  --set configuration.azure.storageAccountId=$BACKUP_STORAGE \
  --set configuration.azure.backupStorageAccountId=$BACKUP_STORAGE \
  --set configuration.azure.useMsi=true

# Create daily backup schedule
velero schedule create daily-backup \
  --schedule="0 2 * * *" \
  --include-namespaces '*' \
  --ttl 720h  # 30 days
```

### Monitoring Alerts Configuration

```bicep
// Action Group for Alerts
resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = if (enableAlerts && !empty(alertEmails)) {
  name: 'aks-${clusterName}-alerts'
  location: 'global'
  tags: tags
  properties: {
    groupShortName: 'aks-alert'
    enabled: true
    emailReceivers: [
      for email in alertEmails:
      {
        name: replace(email, '@', '-')
        emailAddress: email
        useCommonAlertSchema: true
      }
    ]
  }
}

// CPU High Alert
resource cpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (enableAlerts) {
  name: 'aks-${clusterName}-cpu-high'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when cluster CPU usage exceeds 80%'
    severity: 2
    enabled: true
    scopes: [aks.id]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'High CPU'
          metricName: 'node_cpu_percent'
          operator: 'GreaterThan'
          threshold: 80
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

// Node Count Alert (scale-up needed)
resource nodeCountAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (enableAlerts) {
  name: 'aks-${clusterName}-node-count'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when cluster reaches max node count'
    severity: 1
    enabled: true
    scopes: [aks.id]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    crite