@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Primary Azure region')
param location string = resourceGroup().location

@description('Secondary Azure region')
param secondaryLocation string = 'westus2'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('AKS node count per stamp')
param aksNodeCount int = 3

@description('AKS VM size')
param aksVmSize string = 'Standard_D4s_v3'

@description('Cosmos DB consistency level')
param cosmosConsistencyLevel string = 'Session'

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
var frontDoorProfileName = 'afd-${projectName}-${resourceSuffix}'
var frontDoorEndpointName = 'fde-${projectName}-${resourceSuffix}'
var wafPolicyName = 'waf${projectName}${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var aksPrimaryName = 'aks-${projectName}-primary-${resourceSuffix}'
var aksSecondaryName = 'aks-${projectName}-secondary-${resourceSuffix}'
var cosmosName = 'cosmos-${projectName}-${resourceSuffix}'
var evhnsName = 'evhns-${projectName}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics Workspace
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
// Azure Front Door Premium with WAF
// ---------------------------------------------------------------------------

resource frontDoorProfile 'Microsoft.Cdn/profiles@2023-05-01' = {
  name: frontDoorProfileName
  location: 'global'
  tags: commonTags
  sku: {
    name: 'Premium_AzureFrontDoor'
  }
}

resource frontDoorEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2023-05-01' = {
  name: frontDoorEndpointName
  parent: frontDoorProfile
  location: 'global'
  tags: commonTags
  properties: {
    enabledState: 'Enabled'
  }
}

resource wafPolicy 'Microsoft.Network/frontDoorWebApplicationFirewallPolicies@2022-05-01' = {
  name: wafPolicyName
  location: 'global'
  tags: commonTags
  sku: {
    name: 'Premium_AzureFrontDoor'
  }
  properties: {
    policySettings: {
      enabledState: 'Enabled'
      mode: 'Prevention'
    }
    managedRules: {
      managedRuleSets: [
        {
          ruleSetType: 'Microsoft_DefaultRuleSet'
          ruleSetVersion: '2.1'
          ruleSetAction: 'Block'
        }
      ]
    }
  }
}

// ---------------------------------------------------------------------------
// Key Vault (primary region)
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'premium'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
  }
}

// ---------------------------------------------------------------------------
// AKS — Primary stamp
// ---------------------------------------------------------------------------

// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksPrimaryAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, aksPrimaryName, 'aksPrimary')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        name: 'system'
        count: aksNodeCount
        vmSize: aksVmSize
        osDiskSizeGB: 128
        availabilityZones: [1, 2, 3]
        enableAutoScaling: true
        minCount: aksNodeCount
        maxCount: aksNodeCount * 3
        mode: 'System'
        osType: 'Linux'
      }
    ]
    skuTier: 'Free'
    disableLocalAccounts: false
    publicNetworkAccess: 'Enabled'
    enableStorageProfileDiskCSIDriver: true
    enableStorageProfileFileCSIDriver: true
    enableStorageProfileSnapshotController: true
    omsAgentEnabled: true
    omsAgentUseAADAuth: false
    azurePolicyEnabled: false
    autoUpgradeProfile: { upgradeChannel: 'none' }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${aksPrimaryName}_${location}'
    networkPlugin: 'azure'
    loadBalancerSku: 'standard'
    monitoringWorkspaceResourceId: logAnalytics.id
    name: aksPrimaryName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    dnsPrefix: '${projectName}-primary'
    enableTelemetry: enableAvmTelemetry
  }
}

resource aksPrimary 'Microsoft.ContainerService/managedClusters@2023-05-01' existing = {
  name: aksPrimaryName
}

// ---------------------------------------------------------------------------
// AKS — Secondary stamp
// ---------------------------------------------------------------------------

module aksSecondaryAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, aksSecondaryName, 'aksSecondary')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        name: 'system'
        count: aksNodeCount
        vmSize: aksVmSize
        osDiskSizeGB: 128
        availabilityZones: [1, 2, 3]
        enableAutoScaling: true
        minCount: aksNodeCount
        maxCount: aksNodeCount * 3
        mode: 'System'
        osType: 'Linux'
      }
    ]
    skuTier: 'Free'
    disableLocalAccounts: false
    publicNetworkAccess: 'Enabled'
    enableStorageProfileDiskCSIDriver: true
    enableStorageProfileFileCSIDriver: true
    enableStorageProfileSnapshotController: true
    omsAgentEnabled: true
    omsAgentUseAADAuth: false
    azurePolicyEnabled: false
    autoUpgradeProfile: { upgradeChannel: 'none' }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${aksSecondaryName}_${secondaryLocation}'
    networkPlugin: 'azure'
    loadBalancerSku: 'standard'
    monitoringWorkspaceResourceId: logAnalytics.id
    name: aksSecondaryName
    location: secondaryLocation
    tags: union(commonTags, { Stamp: 'secondary' })
    managedIdentities: {
      systemAssigned: true
    }
    dnsPrefix: '${projectName}-secondary'
    enableTelemetry: enableAvmTelemetry
  }
}

resource aksSecondary 'Microsoft.ContainerService/managedClusters@2023-05-01' existing = {
  name: aksSecondaryName
}

// ---------------------------------------------------------------------------
// Cosmos DB — globally distributed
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
      defaultConsistencyLevel: cosmosConsistencyLevel
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: true
      }
      {
        locationName: secondaryLocation
        failoverPriority: 1
        isZoneRedundant: true
      }
    ]
    enableMultipleWriteLocations: false
  }
}

resource cosmosDatabase 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' = {
  name: 'db-${projectName}'
  parent: cosmosAccount
  properties: {
    resource: {
      id: 'db-${projectName}'
    }
  }
}

resource cosmosContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  name: 'events'
  parent: cosmosDatabase
  properties: {
    resource: {
      id: 'events'
      partitionKey: {
        paths: ['/tenantId']
        kind: 'Hash'
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Event Hubs Namespace
// ---------------------------------------------------------------------------

resource evhNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' = {
  name: evhnsName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: 2
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource evhHealthEvents 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'health-events'
  parent: evhNamespace
  properties: {
    partitionCount: 4
    messageRetentionInDays: 7
  }
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource aksPrimaryDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-aks-primary-${resourceSuffix}'
  scope: aksPrimary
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
  dependsOn: [
    aksPrimaryAvm
  ]
}

resource cosmosDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cosmos-${resourceSuffix}'
  scope: cosmosAccount
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'DataPlaneRequests'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Requests'
        enabled: true
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output frontDoorEndpointHostname string = frontDoorEndpoint.properties.hostName
output aksPrimaryId string = aksPrimary.id
output aksSecondaryId string = aksSecondary.id
output cosmosEndpoint string = cosmosAccount.properties.documentEndpoint
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
