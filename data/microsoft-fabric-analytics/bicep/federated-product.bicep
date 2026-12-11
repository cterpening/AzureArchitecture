@minLength(3)
@maxLength(24)
param storageAccountName string
param location string
param tags object
@minLength(36)
@maxLength(36)
param workspaceId string
@minLength(36)
@maxLength(36)
param identityPrincipalId string
@minLength(36)
@maxLength(36)
param producerGroupId string
param publisherSubnetId string
param workspaceResourceId string
param warehouseIngest bool = false
param recoveryArchive object?

resource account 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    isHnsEnabled: true
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    publicNetworkAccess: 'Enabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'None'
      virtualNetworkRules: [{ id: publisherSubnetId, action: 'Allow' }]
      resourceAccessRules: [{
        tenantId: tenant().tenantId
        resourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourcegroups/Fabric/providers/Microsoft.Fabric/workspaces/${workspaceId}'
      }]
    }
  }
}

resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: account
  name: 'default'
}
resource published 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobs
  name: 'published'
  properties: { publicAccess: 'None' }
}

resource audit 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'published-blob-audit'
  scope: blobs
  properties: {
    workspaceId: workspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logs: [for category in ['StorageRead', 'StorageWrite', 'StorageDelete']: {
      category: category
      enabled: true
    }]
  }
}

var delegator = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'db58b8e5-c6ad-4a2a-8342-4190687cbf4a')
var reader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var contributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')

resource checkpoints 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = if (recoveryArchive != null) {
  parent: blobs
  name: 'recovery-checkpoints'
  properties: { publicAccess: 'None' }
}

resource retention 'Microsoft.Storage/storageAccounts/blobServices/containers/immutabilityPolicies@2023-05-01' = if (recoveryArchive != null) {
  parent: checkpoints
  name: 'default'
  properties: { immutabilityPeriodSinceCreationInDays: recoveryArchive!.retentionDays }
}

resource checkpointWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (recoveryArchive != null) {
  scope: checkpoints
  name: guid(checkpoints.id, contributor, recoveryArchive!.writerObjectId)
  properties: {
    principalId: toLower(recoveryArchive!.writerObjectId) == toLower(recoveryArchive!.readerObjectId) ? fail('Use separate archive writer and reader identities.') : recoveryArchive!.writerObjectId
    principalType: 'ServicePrincipal'
    roleDefinitionId: contributor
  }
}

resource checkpointReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (recoveryArchive != null) {
  scope: checkpoints
  name: guid(checkpoints.id, reader, recoveryArchive!.readerObjectId)
  properties: { principalId: recoveryArchive!.readerObjectId, principalType: 'ServicePrincipal', roleDefinitionId: reader }
}

resource warehouseLanding 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = if (warehouseIngest) {
  parent: blobs
  name: 'warehouse-ingest'
  properties: { publicAccess: 'None' }
}

resource warehouseReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (warehouseIngest) {
  scope: warehouseLanding
  name: guid(warehouseLanding.id, reader, identityPrincipalId)
  properties: { roleDefinitionId: reader, principalId: identityPrincipalId, principalType: 'ServicePrincipal' }
}

resource warehousePublisher 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (warehouseIngest) {
  scope: warehouseLanding
  name: guid(warehouseLanding.id, contributor, producerGroupId)
  properties: { roleDefinitionId: contributor, principalId: producerGroupId, principalType: 'Group' }
}

resource workspaceDelegator 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(account.id, delegator, identityPrincipalId)
  scope: account
  properties: {
    roleDefinitionId: delegator
    principalId: identityPrincipalId
    principalType: 'ServicePrincipal'
  }
}
resource workspaceReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(published.id, reader, identityPrincipalId)
  scope: published
  properties: {
    roleDefinitionId: reader
    principalId: identityPrincipalId
    principalType: 'ServicePrincipal'
  }
}
resource publisher 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(published.id, contributor, producerGroupId)
  scope: published
  properties: {
    roleDefinitionId: contributor
    principalId: producerGroupId
    principalType: 'Group'
  }
}
