targetScope = 'resourceGroup'

@minLength(2)
@maxLength(15)
param projectName string = 'quantumapp'
@allowed(['dev', 'test', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
@minLength(3)
@maxLength(24)
@description('Globally unique lowercase letters and digits. Use a dedicated storage account.')
param storageAccountName string
@minLength(1)
@description('Approved IonQ SKU from the subscription offering list for this region.')
param providerSku string
param submitterGroupId string = ''
param enableMonitoring bool = true
param owner string = 'platform-team'
param costCenter string = 'engineering'

var name = '${projectName}-${environment}'
var tags = {
  Workload: projectName
  Environment: environment
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowSharedKeyAccess: false
    allowBlobPublicAccess: false
    publicNetworkAccess: 'Enabled'
  }
}
resource workspace 'Microsoft.Quantum/workspaces@2026-06-15-preview' = {
  name: 'qw-${name}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    workspaceKind: 'V1'
    storageAccount: storage.id
    apiKeyEnabled: false
    providers: [
      { providerId: 'ionq', providerSku: providerSku }
    ]
  }
}
var storageRoles = [
  '17d1049b-9a84-46fb-8f53-869881c3d3ab' // Storage Account Contributor
  'ba92f5b4-2d11-453d-a403-e96b0029c9fe' // Storage Blob Data Contributor
]
resource storageGrants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for role in storageRoles: {
  name: guid(storage.id, workspace.id, role)
  scope: storage
  properties: {
    principalId: workspace.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', role)
  }
}]
var submitRole = 'c1410b24-3e69-4857-8f86-4d0a2e603250'
resource submitter 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(submitterGroupId)) {
  name: guid(workspace.id, submitterGroupId, submitRole)
  scope: workspace
  properties: {
    principalId: submitterGroupId
    principalType: 'Group'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', submitRole)
  }
}

resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = if (enableMonitoring) {
  name: 'law-${name}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}
resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'quantum-job-storage'
  scope: blobs
  properties: {
    workspaceId: logs!.id
    logAnalyticsDestinationType: 'Dedicated'
    logs: [for category in ['StorageRead', 'StorageWrite', 'StorageDelete']: {
      category: category
      enabled: true
    }]
  }
}

output workspaceId string = workspace.id
output workspaceLocation string = location
