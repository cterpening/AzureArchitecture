// =============================================================================
// Microsoft Fabric Analytics Platform
// Azure Architecture Center - CAF-aligned Bicep template
// Note: Microsoft Fabric capacity is provisioned via Bicep.
// Fabric workspaces, items, and data connections require the Fabric portal
// or PowerShell/REST API post-deployment.
// =============================================================================

@minLength(2)
@maxLength(12)
param projectName string
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
param resourceSuffix string = ''
param owner string = 'Data-Team'
param costCenter string = 'Analytics'
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
@description('Fabric capacity SKU (F2, F4, F8, F16, F32, F64, F128, F256, F512, F1024, F2048)')
param fabricCapacitySku string = 'F2'
param fabricAdminEmail string = 'admin@example.com'
@description('Create a new paid capacity. Set false when the consumer workspace already has an F capacity.')
param deployFabricCapacity bool = true
@description('Existing valid name to preserve when adopting a capacity with this deployment.')
param capacityNameOverride string = ''

type productConfig = {
  storageAccountName: string
  workspaceId: string
  identityPrincipalId: string
  producerGroupId: string
  publisherSubnetId: string
  warehouseIngest: bool?
  recoveryArchive: {
    writerObjectId: string
    readerObjectId: string
    @minValue(1)
    @maxValue(146000)
    retentionDays: int
  }?
}

@description('Optional governed ADLS product and authorized Fabric workspace in this tenant.')
param federatedProduct productConfig?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)
var fabricName = empty(capacityNameOverride)
  ? toLower('fabric${projectName}${environment}${shortSuffix}')
  : capacityNameOverride
var storageName = 'st${projectName}${shortSuffix}'
var kvName = replace('${take('kv-${projectName}-${environment}', 17)}-${shortSuffix}', '--', '-')
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var idName = 'id-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: idName
  location: location
  tags: commonTags
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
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

// ADLS Gen2 OneLake companion storage
resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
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

// Microsoft Fabric Capacity
module fabricCapacityAvm 'br/public:avm/res/fabric/capacity:0.1.2' = if (deployFabricCapacity) {
  name: 'avm-${uniqueString(deployment().name, fabricName, 'fabricCapacity')}'
  params: {
    adminMembers: [fabricAdminEmail]
    name: fabricName
    location: location
    tags: commonTags
    skuName: fabricCapacitySku
    enableTelemetry: enableAvmTelemetry
  }
}

resource fabricCapacity 'Microsoft.Fabric/capacities@2023-11-01' existing = if (deployFabricCapacity) {
  name: fabricName
}

module product '../bicep/federated-product.bicep' = if (federatedProduct != null) {
  name: 'product-${uniqueString(resourceGroup().id, federatedProduct!.storageAccountName)}'
  params: {
    storageAccountName: federatedProduct!.storageAccountName
    workspaceId: federatedProduct!.workspaceId
    identityPrincipalId: federatedProduct!.identityPrincipalId
    producerGroupId: federatedProduct!.producerGroupId
    publisherSubnetId: federatedProduct!.publisherSubnetId
    warehouseIngest: federatedProduct!.?warehouseIngest ?? false
    recoveryArchive: federatedProduct!.?recoveryArchive
    workspaceResourceId: logAnalytics.id
    location: location
    tags: commonTags
  }
}

output shortcutContract object = federatedProduct != null
  ? {
      tenantId: tenant().tenantId
      workspaceId: federatedProduct!.workspaceId
      identityPrincipalId: federatedProduct!.identityPrincipalId
      storageAccountName: federatedProduct!.storageAccountName
    }
  : {}
output fabricCapacityId string = deployFabricCapacity ? fabricCapacity.id : ''
output recoveryContract object = federatedProduct.?recoveryArchive != null ? {
  region: location
  workspaceId: federatedProduct!.workspaceId
  identityPrincipalId: federatedProduct!.identityPrincipalId
  archiveUrl: 'https://${federatedProduct!.storageAccountName}.blob.${az.environment().suffixes.storage}/recovery-checkpoints'
} : {}
output warehouseContract object = (federatedProduct.?warehouseIngest ?? false) ? {
  workspaceId: federatedProduct!.workspaceId
  identityPrincipalId: federatedProduct!.identityPrincipalId
  sourceRoot: 'https://${federatedProduct!.storageAccountName}.dfs.${az.environment().suffixes.storage}/warehouse-ingest'
} : {}
output fabricCapacityName string = deployFabricCapacity ? fabricCapacity.name : ''
output storageAccountName string = storage.name
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
