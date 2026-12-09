targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------

@description('Short project name (max 12 characters).')
@maxLength(12)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string

@description('Primary Azure region for all resources.')
param location string = resourceGroup().location

@description('Owner email or alias for tagging.')
param owner string

@description('Cost center code for tagging.')
param costCenter string

@description('Additional tags to merge onto all resources.')
param tags object = {}

// Networking
@description('VNet address space.')
param vnetAddressSpace string = '10.20.0.0/16'

@description('AKS subnet prefix.')
param aksSubnetPrefix string = '10.20.1.0/24'

@description('Data subnet prefix.')
param dataSubnetPrefix string = '10.20.2.0/24'

@description('APIM subnet prefix.')
param apimSubnetPrefix string = '10.20.3.0/24'

// AKS
@description('Optional version offered in the target region. Leave empty for the AKS default.')
param kubernetesVersion string = ''

@description('System node pool VM size.')
param systemVmSize string = 'Standard_D2ds_v5'

@description('Game server node pool VM size.')
param gameVmSize string = 'Standard_F8s_v2'

@description('Game server node pool minimum count.')
@minValue(1)
param gameNodeMinCount int = 2

@description('Game server node pool maximum count.')
@minValue(1)
param gameNodeMaxCount int = 20

// Cosmos DB
@description('Cosmos DB default consistency level.')
@allowed(['Eventual', 'ConsistentPrefix', 'Session', 'BoundedStaleness', 'Strong'])
param cosmosConsistencyLevel string = 'Session'

@description('Additional Cosmos DB read regions.')
param cosmosAdditionalRegions array = []

// Redis
@description('Redis Cache SKU name.')
@allowed(['Basic', 'Standard', 'Premium'])
param redisSku string = 'Standard'

@description('Redis Cache family.')
@allowed(['C', 'P'])
param redisFamily string = 'C'

@description('Redis Cache capacity.')
param redisCapacity int = 1

// Event Hubs
@description('Event Hubs namespace SKU.')
@allowed(['Basic', 'Standard', 'Premium'])
param eventhubSku string = 'Standard'

@description('Event Hubs namespace capacity (throughput units).')
param eventhubCapacity int = 2

// Optional features
@description('Enable Azure Web PubSub.')
param enableWebPubSub bool = false

@description('Enable Azure API Management.')
param enableApiManagement bool = false

@description('APIM publisher email (required when enableApiManagement = true).')
param apimPublisherEmail string = ''

@description('APIM publisher name.')
param apimPublisherName string = ''

@description('APIM SKU name.')
param apimSkuName string = 'Developer_1'

@description('Enable Azure Front Door for asset CDN.')
param enableFrontDoor bool = false

// Observability
@description('Log Analytics retention in days.')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Key Vault SKU.')
@allowed(['standard', 'premium'])
param keyVaultSku string = 'standard'

@description('Object ID of the deploying identity granted Key Vault Administrator during initial provisioning.')
param deployerPrincipalId string = ''

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var namePrefix = '${projectName}-${environment}'

var defaultTags = {
  environment: environment
  application: 'gaming-backend'
  managedBy: 'bicep'
  owner: owner
  costCenter: costCenter
  dataClassification: 'internal'
}

var allTags = union(defaultTags, tags)

var suffixLength = 4
var uniqueSuffix = substring(uniqueString(resourceGroup().id), 0, suffixLength)

var cosmosAccountName = 'cosmos-${namePrefix}-${uniqueSuffix}'
var storageAccountName = 'st${replace(namePrefix, '-', '')}${uniqueSuffix}'
var aksClusterName = 'aks-${namePrefix}'
var logAnalyticsName = 'law-${namePrefix}'
var appInsightsName = 'appi-${namePrefix}'
var keyVaultName = 'kv-${namePrefix}'
var redisName = 'redis-${namePrefix}'
var eventhubNamespaceName = 'evhns-${namePrefix}'
var webPubSubName = 'wps-${namePrefix}'
var frontDoorName = 'afd-${namePrefix}'
var apimName = 'apim-${namePrefix}'
var vnetName = 'vnet-${namePrefix}'

// ---------------------------------------------------------------------------
// Modules
// ---------------------------------------------------------------------------

module monitoring '../bicep/modules/monitoring.bicep' = {
  name: 'monitoring'
  params: {
    logAnalyticsName: logAnalyticsName
    appInsightsName: appInsightsName
    location: location
    logRetentionDays: logRetentionDays
    tags: allTags
  }
}

module gameServers 'modules/game-servers.bicep' = {
  name: 'game-servers'
  params: {
    enableAvmTelemetry: enableAvmTelemetry

    aksClusterName: aksClusterName
    vnetName: vnetName
    aksSubnetPrefix: aksSubnetPrefix
    dataSubnetPrefix: dataSubnetPrefix
    apimSubnetPrefix: apimSubnetPrefix
    vnetAddressSpace: vnetAddressSpace
    location: location
    kubernetesVersion: kubernetesVersion
    systemVmSize: systemVmSize
    gameVmSize: gameVmSize
    gameNodeMinCount: gameNodeMinCount
    gameNodeMaxCount: gameNodeMaxCount
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    tags: allTags
  }
}

module data '../bicep/modules/data.bicep' = {
  name: 'data'
  params: {
    cosmosAccountName: cosmosAccountName
    redisName: redisName
    storageAccountName: storageAccountName
    eventhubNamespaceName: eventhubNamespaceName
    location: location
    cosmosConsistencyLevel: cosmosConsistencyLevel
    cosmosAdditionalRegions: cosmosAdditionalRegions
    redisSku: redisSku
    redisFamily: redisFamily
    redisCapacity: redisCapacity
    eventhubSku: eventhubSku
    eventhubCapacity: eventhubCapacity
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    tags: allTags
  }
}

module realtime '../bicep/modules/realtime.bicep' = {
  name: 'realtime'
  params: {
    enableWebPubSub: enableWebPubSub
    webPubSubName: webPubSubName
    enableApiManagement: enableApiManagement
    apimName: apimName
    apimPublisherEmail: apimPublisherEmail
    apimPublisherName: apimPublisherName
    apimSkuName: apimSkuName
    enableFrontDoor: enableFrontDoor
    frontDoorName: frontDoorName
    storagePrimaryBlobHost: data.outputs.storagePrimaryBlobHost
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    location: location
    tags: allTags
  }
}

module keyVault '../bicep/modules/key-vault.bicep' = {
  name: 'key-vault'
  params: {
    keyVaultName: keyVaultName
    location: location
    keyVaultSku: keyVaultSku
    environment: environment
    aksIdentityPrincipalId: gameServers.outputs.aksIdentityPrincipalId
    deployerPrincipalId: deployerPrincipalId
    tags: allTags
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output resourceGroupName string = resourceGroup().name
output aksClusterName string = gameServers.outputs.aksClusterName
output cosmosAccountEndpoint string = data.outputs.cosmosAccountEndpoint
output redisHostname string = data.outputs.redisHostname
output eventhubNamespaceName string = data.outputs.eventhubNamespaceName
output storageAccountName string = data.outputs.storageAccountName
output logAnalyticsWorkspaceId string = monitoring.outputs.logAnalyticsWorkspaceId
output keyVaultUri string = keyVault.outputs.keyVaultUri
output webPubSubHostname string = realtime.outputs.webPubSubHostname
output apimGatewayUrl string = realtime.outputs.apimGatewayUrl
output frontDoorEndpointHostname string = realtime.outputs.frontDoorEndpointHostname
