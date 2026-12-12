param storageName string
param location string = resourceGroup().location
param workspaceId string
param tags object = {}
var resourceTags = union({
  Environment: 'dev'
  Workload: 'reviewed-storage'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
resource records 'Microsoft.Storage/storageAccounts@2024-01-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  tags: resourceTags
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    publicNetworkAccess: 'Disabled'
  }
}
resource audit 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'reviewed-audit'
  scope: records
  properties: {
    workspaceId: workspaceId
    metrics: [{ category: 'Transaction', enabled: true }]
  }
}
output storageId string = records.id
