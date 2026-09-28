@description('Project name (max 14 chars, lowercase alphanumeric).')
@maxLength(14)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('Log Analytics retention in days.')
param logRetentionDays int = 30

@description('Resource owner.')
param owner string

@description('Cost center.')
param costCenter string

@description('Additional tags.')
param tags object = {}

var resourceSuffix = take(uniqueString(resourceGroup().id, projectName), 6)
var commonTags = union({
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}, tags)

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${projectName}${resourceSuffix}'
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
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource sharedDataContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/shared-data'
  properties: {
    publicAccess: 'None'
  }
}

resource dataShareAccount 'Microsoft.DataShare/accounts@2021-08-01' = {
  name: 'dsa-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
}

resource dataShare 'Microsoft.DataShare/accounts/shares@2021-08-01' = {
  parent: dataShareAccount
  name: '${projectName}-share'
  properties: {
    shareKind: 'CopyBased'
    terms: 'Data shared under NDA'
    description: 'Daily snapshot data share'
  }
}

resource roleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, dataShareAccount.id, 'Storage Blob Data Reader')
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
    principalId: dataShareAccount.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-dsa'
  scope: dataShareAccount
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'ShareSubscriptionOperations'
        enabled: true
      }
      {
        category: 'ShareOperations'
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

output resourceGroupName string = resourceGroup().name
output dataShareAccountName string = dataShareAccount.name
output dataShareName string = dataShare.name
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
