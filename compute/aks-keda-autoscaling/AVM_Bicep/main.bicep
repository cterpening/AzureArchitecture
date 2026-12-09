@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('System node pool count')
param systemNodeCount int = 3

@description('System node pool VM size')
param systemVmSize string = 'Standard_D4s_v3'

@description('Workload node pool VM size')
param workloadVmSize string = 'Standard_D4s_v3'

@description('Workload node pool maximum node count')
param workloadMaxNodes int = 10

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var acrName = 'acr${projectName}${resourceSuffix}'
var aksName = 'aks-${projectName}-${environment}-${resourceSuffix}'
var sbName = 'sb-${projectName}-${environment}-${resourceSuffix}'
var storageAccountName = 'st${projectName}${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// Container Registry
// ---------------------------------------------------------------------------

resource acr 'Microsoft.ContainerRegistry/registries@2023-01-01-preview' = {
  name: acrName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    adminUserEnabled: false
  }
}

// ---------------------------------------------------------------------------
// AKS Cluster with KEDA add-on
// ---------------------------------------------------------------------------

resource aks 'Microsoft.ContainerService/managedClusters@2023-05-01' = {
  name: aksName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    dnsPrefix: '${projectName}-${environment}'
    agentPoolProfiles: [
      {
        name: 'system'
        count: systemNodeCount
        vmSize: systemVmSize
        osDiskSizeGB: 128
        availabilityZones: ['1', '2', '3']
        enableAutoScaling: true
        minCount: systemNodeCount
        maxCount: systemNodeCount * 3
        mode: 'System'
        osType: 'Linux'
      }
      {
        name: 'workload'
        count: 1
        vmSize: workloadVmSize
        osDiskSizeGB: 128
        availabilityZones: ['1', '2', '3']
        enableAutoScaling: true
        minCount: 0
        maxCount: workloadMaxNodes
        mode: 'User'
        osType: 'Linux'
      }
    ]
    networkProfile: {
      networkPlugin: 'azure'
      loadBalancerSku: 'standard'
    }
    addonProfiles: {
      omsagent: {
        enabled: true
        config: {
          logAnalyticsWorkspaceResourceID: logAnalytics.id
        }
      }
      azureKeyvaultSecretsProvider: {
        enabled: true
        config: {
          enableSecretRotation: 'true'
        }
      }
    }
    workloadAutoScalerProfile: {
      keda: {
        enabled: true
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Service Bus (KEDA scaler trigger source)
// ---------------------------------------------------------------------------

// The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
module serviceBusAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, sbName, 'serviceBus')}'
  params: {
    name: sbName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    skuObject: {
      name: 'Standard'
      tier: 'Standard'
    }
    disableLocalAuth: false
    authorizationRules: []
    requireInfrastructureEncryption: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource serviceBus 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: sbName
}

resource queueWorkload 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  name: 'workload-tasks'
  parent: serviceBus
  properties: {
    maxDeliveryCount: 10
    deadLetteringOnMessageExpiration: true
    lockDuration: 'PT30S'
    defaultMessageTimeToLive: 'P7D'
  }
  dependsOn: [
    serviceBusAvm
  ]
}

// ---------------------------------------------------------------------------
// Storage Account (KEDA blob scaler)
// ---------------------------------------------------------------------------

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

resource tasksContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/tasks'
  properties: {
    publicAccess: 'None'
  }
}

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource aksDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-aks-${resourceSuffix}'
  scope: aks
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'kube-apiserver'
        enabled: true
      }
      {
        category: 'kube-controller-manager'
        enabled: true
      }
      {
        category: 'kube-scheduler'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

resource sbDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sb-${resourceSuffix}'
  scope: serviceBus
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'OperationalLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    serviceBusAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output aksClusterId string = aks.id
output aksClusterName string = aks.name
output acrLoginServer string = acr.properties.loginServer
output serviceBusNamespaceName string = serviceBus.name
output storageAccountName string = storageAccount.name
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
