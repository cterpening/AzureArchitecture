targetScope = 'resourceGroup'

@description('Globally unique alphanumeric suffix (lower case) for this disposable site.')
@minLength(4)
@maxLength(18)
param siteName string

@description('Directory expected to own the pilot subscription.')
param expectedTenant string
param ownerGroupId string
param workspaceId string
param operatorCidr string
param hostWorkload bool = true
param location string = resourceGroup().location
param environment string = 'test'
param owner string
param costCenter string
param dataClassification string = 'Internal'

var tags = { Environment: environment, Workload: 'tenant-migration', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification, ManagedBy: 'Bicep' }
var prefix = tenant().tenantId =~ expectedTenant ? siteName : fail('Wrong tenant for this pilot.')
var blobReader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
var blobContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')

resource account 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'st${prefix}'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowSharedKeyAccess: false
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  name: 'default'
  parent: account
  properties: {
    deleteRetentionPolicy: { enabled: true, days: 7 }
    isVersioningEnabled: true
  }
}
resource container 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobs
  name: 'pilot'
  properties: { publicAccess: 'None' }
}
resource teamGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: container
  name: guid(container.id, ownerGroupId, blobContributor)
  properties: { principalId: ownerGroupId, roleDefinitionId: blobContributor, principalType: 'Group' }
}
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = if (hostWorkload) {
  name: 'plan-${prefix}'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: 'B1', tier: 'Basic' }
  properties: { reserved: true }
}
resource app 'Microsoft.Web/sites@2023-12-01' = if (hostWorkload) {
  name: 'app-${prefix}'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan!.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'PYTHON|3.12'
      appCommandLine: 'python /home/site/wwwroot/app.py'
      alwaysOn: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      ipSecurityRestrictionsDefaultAction: 'Deny'
      ipSecurityRestrictions: [
        { name: 'PilotOperator', priority: 100, action: 'Allow', ipAddress: endsWith(operatorCidr, '/0') ? fail('Use the pilot operator CIDR.') : operatorCidr }
      ]
      scmIpSecurityRestrictionsUseMain: true
      appSettings: [
        { name: 'PILOT_BLOB_URL', value: '${account.properties.primaryEndpoints.blob}pilot/pilot.json' }
      ]
    }
  }
}
module readerGrant 'reader.bicep' = if (hostWorkload) {
  name: 'workload-reader-${prefix}'
  params: { accountName: account.name, principalId: app!.identity.principalId, readerRoleId: blobReader }
  dependsOn: [container]
}
resource ftp 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2023-12-01' = if (hostWorkload) {
  name: 'ftp'
  parent: app
  properties: { allow: false }
}
resource scm 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2023-12-01' = if (hostWorkload) {
  name: 'scm'
  parent: app
  properties: { allow: false }
}
resource blobDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: blobs
  name: 'pilot-logs'
  properties: {
    workspaceId: workspaceId
    logs: [ { category: 'StorageRead', enabled: true }, { category: 'StorageWrite', enabled: true }, { category: 'StorageDelete', enabled: true } ]
  }
}
resource appDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (hostWorkload) {
  scope: app!
  name: 'pilot-logs'
  properties: { workspaceId: workspaceId, logs: [ { category: 'AppServiceHTTPLogs', enabled: true } ] }
}

output pilot object = {
  tenant: tenant().tenantId
  subscription: subscription().subscriptionId
  resourceGroup: resourceGroup().name
  containerId: container.id
  blobUrl: '${account.properties.primaryEndpoints.blob}pilot/pilot.json'
  ownerGroup: ownerGroupId
  appId: hostWorkload ? app!.id : ''
  appPrincipal: hostWorkload ? app!.identity.principalId : ''
  endpoint: hostWorkload ? 'https://${app!.properties.defaultHostName}/canary' : ''
}
