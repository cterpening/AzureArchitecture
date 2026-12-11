// =============================================================================
// Azure Synapse Analytics End-to-End
// Azure Architecture Center - CAF-aligned Bicep template
// =============================================================================

import { CaptureSettings } from '../bicep/cdc-capture.bicep'

@description('Optional inventory change capture for the Synapse Spark lakehouse job.')
param cdcCapture CaptureSettings?

@description('Project name (lowercase alphanumeric, max 12 chars)')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource name suffix')
param resourceSuffix string = ''

@description('Owner tag value')
param owner string = 'Data-Team'

@description('Cost center tag value')
param costCenter string = 'Analytics'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Synapse SQL admin login')
param synapseAdminLogin string = 'sqladmin'

@description('Synapse SQL admin password')
@secure()
param synapseAdminPassword string

@description('ADLS Gen2 replication type')
@allowed(['LRS', 'ZRS', 'GRS', 'GZRS'])
param storageReplication string = 'LRS'

@description('Deploy dedicated SQL pool')
param enableDedicatedSqlPool bool = false

// =============================================================================
// Variables
// =============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)

var synapseName = 'syn-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

// =============================================================================
// User-Assigned Managed Identity
// =============================================================================

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// =============================================================================
// Log Analytics
// =============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
  }
}

// =============================================================================
// ADLS Gen2 Storage Account
// =============================================================================

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  tags: commonTags
  sku: {
    name: 'Standard_${storageReplication}'
  }
  properties: {
    isHnsEnabled: true
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storage
  name: 'default'
}

resource rawContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'raw'
  properties: { publicAccess: 'None' }
}

resource curatedContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'curated'
  properties: { publicAccess: 'None' }
}

resource synapseContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'synapse'
  properties: { publicAccess: 'None' }
}

// =============================================================================
// Key Vault
// =============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: tenant().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// =============================================================================
// Synapse Analytics Workspace
// =============================================================================

// The module passes the storage resource ID alongside the existing DFS URL, and omits an empty SQL password. Managed VNet workspaces retain the specified connectivity and the original SQL credentials.
module synapseWorkspaceAvm 'br/public:avm/res/synapse/workspace:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, synapseName, 'synapseWorkspace')}'
  params: {
    managedVirtualNetwork: 'default' == 'default'
    defaultDataLakeStorageFilesystem: 'synapse'
    accountUrl: storage.properties.primaryEndpoints.dfs
    defaultDataLakeStorageAccountResourceId: storage.id
    name: synapseName
    location: location
    tags: commonTags
    sqlAdministratorLogin: synapseAdminLogin
    sqlAdministratorLoginPassword: synapseAdminPassword
    managedResourceGroupName: '${synapseName}-managed-rg'
    enableTelemetry: enableAvmTelemetry
  }
}

resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' existing = {
  name: synapseName
}

resource synapseFirewallAzure 'Microsoft.Synapse/workspaces/firewallRules@2021-06-01' = {
  parent: synapseWorkspace
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
  dependsOn: [
    synapseWorkspaceAvm
  ]
}

resource synapseSparkPool 'Microsoft.Synapse/workspaces/bigDataPools@2021-06-01' = {
  parent: synapseWorkspace
  name: 'sparkpool'
  location: location
  tags: commonTags
  properties: {
    nodeSize: 'Small'
    nodeSizeFamily: 'MemoryOptimized'
    autoScale: {
      enabled: true
      minNodeCount: 3
      maxNodeCount: 10
    }
    autoPause: {
      enabled: true
      delayInMinutes: 15
    }
    sparkVersion: '3.5'
  }
  dependsOn: [
    synapseWorkspaceAvm
  ]
}

// =============================================================================
// Diagnostic Settings
// =============================================================================

resource synapseDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-syn-${projectName}-${environment}'
  scope: synapseWorkspace
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'SynapseRbacOperations'
        enabled: true
      }
      {
        category: 'GatewayApiRequests'
        enabled: true
      }
      {
        category: 'BuiltinSqlReqsEnded'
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
    synapseWorkspaceAvm
  ]
}

// =============================================================================
// Outputs
// =============================================================================

module cdcSource '../bicep/cdc-capture.bicep' = if (cdcCapture != null) {
  name: 'cdc-${uniqueString(storage.id, cdcCapture!.namespace)}'
  params: { settings: cdcCapture!, storageName: storage.name, location: location, tags: commonTags }
}

output synapseWorkspaceId string = synapseWorkspace.id
output storageAccountName string = storage.name
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
output logAnalyticsWorkspaceId string = logAnalytics.id
