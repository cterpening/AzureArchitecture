@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Alphanumeric resource suffix for uniqueness. An empty value derives a suffix from the resource group.')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('AKS node count')
param aksNodeCount int = 3

@description('AKS VM size')
param aksVmSize string = 'Standard_D4s_v3'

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

var resolvedSuffix = empty(resourceSuffix) ? uniqueString(resourceGroup().id) : resourceSuffix
var logAnalyticsName = 'log-${projectName}-${environment}-${resolvedSuffix}'
var acrName = 'cr${projectName}${resolvedSuffix}'
var aksName = 'aks-${projectName}-${environment}-${resolvedSuffix}'
var sbName = 'sb-${projectName}-${environment}-${resolvedSuffix}'
var cosmosName = 'cosmos-${projectName}-${resolvedSuffix}'
var preferredVaultName = 'kv-${projectName}-${resolvedSuffix}'
var keyVaultName = length(preferredVaultName) <= 24
  ? preferredVaultName
  : 'kv-${take(projectName, 7)}-${uniqueString(preferredVaultName)}'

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
// AKS Cluster with Key Vault Secrets Provider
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
        count: aksNodeCount
        vmSize: aksVmSize
        osDiskSizeGB: 128
        availabilityZones: ['1', '2', '3']
        enableAutoScaling: true
        minCount: aksNodeCount
        maxCount: aksNodeCount * 3
        mode: 'System'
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
  }
}

// ---------------------------------------------------------------------------
// Service Bus (Dapr pub/sub)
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

resource topicOrders 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  name: 'orders'
  parent: serviceBus
  properties: {
    defaultMessageTimeToLive: 'P14D'
  }
  dependsOn: [
    serviceBusAvm
  ]
}

resource subConsumer 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  name: 'microservice-consumer'
  parent: topicOrders
  properties: {
    maxDeliveryCount: 10
  }
}

// ---------------------------------------------------------------------------
// Cosmos DB (Dapr state store)
// ---------------------------------------------------------------------------

resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: cosmosName
  location: location
  tags: commonTags
  kind: 'GlobalDocumentDB'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    databaseAccountOfferType: 'Standard'
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
    capabilities: [
      {
        name: 'EnableServerless'
      }
    ]
  }
}

resource cosmosDb 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' = {
  name: 'dapr-state'
  parent: cosmosAccount
  properties: {
    resource: {
      id: 'dapr-state'
    }
  }
}

resource cosmosContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  name: 'statestore'
  parent: cosmosDb
  properties: {
    resource: {
      id: 'statestore'
      partitionKey: {
        paths: ['/partitionKey']
        kind: 'Hash'
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Key Vault (Dapr secrets)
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
  name: 'diag-aks-${resolvedSuffix}'
  scope: aks
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'kube-apiserver'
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

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output aksClusterId string = aks.id
output aksClusterName string = aks.name
output acrLoginServer string = acr.properties.loginServer
output serviceBusNamespaceName string = serviceBus.name
output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
