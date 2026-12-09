type ModelDeployment = {
  name: string
  version: string
  alias: string
  capacity: int
}
param location string
param tags object
param openaiSkuName string
param documentExportAudience string
param chatModel ModelDeployment
param embeddingModel ModelDeployment
param searchSku string
param searchReplicaCount int
param searchPartitionCount int
param enableSemanticSearch bool
param cosmosConsistencyLevel string
param storageReplicationType string
param appServiceSku string
param enablePrivateEndpoints bool
param vnetAddressSpace string
param allowedIpAddresses string[]
param allowedOrigins string[]
param enableContentSafety bool
param enableMonitoring bool
param logRetentionDays int

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id)
var publicAccess = enablePrivateEndpoints ? 'Disabled' : 'Enabled'
var subnetName = 'app-integration'
var endpointSubnetName = 'private-endpoints'

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = if (enablePrivateEndpoints) {
  name: 'vnet-chat-${suffix}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: [vnetAddressSpace] }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: cidrSubnet(vnetAddressSpace, 26, 0)
          delegations: [{ name: 'app-service', properties: { serviceName: 'Microsoft.Web/serverFarms' } }]
        }
      }
      {
        name: endpointSubnetName
        properties: { addressPrefix: cidrSubnet(vnetAddressSpace, 26, 1), privateEndpointNetworkPolicies: 'Disabled' }
      }
    ]
  }
}

module openaiAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'avm-${uniqueString(deployment().name, 'oai-chat-${suffix}', 'openai')}'
  params: {
    disableLocalAuth: true
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: publicAccess
    name: 'oai-chat-${suffix}'
    location: location
    tags: tags
    kind: 'OpenAI'
    managedIdentities: {
      systemAssigned: true
    }
    sku: openaiSkuName
    customSubDomainName: 'oai-chat-${suffix}'
    enableTelemetry: enableAvmTelemetry
  }
}

resource openai 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = {
  name: 'oai-chat-${suffix}'
}
// Cognitive Services serializes updates to deployments on one account.
@batchSize(1)
resource models 'Microsoft.CognitiveServices/accounts/deployments@2024-10-01' = [
  for spec in [chatModel, embeddingModel]: {
    parent: openai
    name: spec.alias
    sku: { name: 'Standard', capacity: spec.capacity }
    properties: { model: { format: 'OpenAI', name: spec.name, version: spec.version } }
    dependsOn: [
      openaiAvm
    ]
  }
]

resource search 'Microsoft.Search/searchServices@2023-11-01' = {
  name: 'srch-chat-${suffix}'
  location: location
  tags: tags
  sku: { name: searchSku }
  identity: { type: 'SystemAssigned' }
  properties: {
    replicaCount: searchReplicaCount
    partitionCount: searchPartitionCount
    semanticSearch: enableSemanticSearch ? 'standard' : 'disabled'
    disableLocalAuth: true
    publicNetworkAccess: enablePrivateEndpoints ? 'disabled' : 'enabled'
  }
}

resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-05-15' = {
  name: 'cosmos-chat-${suffix}'
  location: location
  kind: 'GlobalDocumentDB'
  identity: { type: 'SystemAssigned' }
  tags: tags
  properties: {
    databaseAccountOfferType: 'Standard'
    consistencyPolicy: union(
      { defaultConsistencyLevel: cosmosConsistencyLevel },
      cosmosConsistencyLevel == 'BoundedStaleness' ? { maxIntervalInSeconds: 5, maxStalenessPrefix: 100 } : {}
    )
    locations: [{ locationName: location, failoverPriority: 0 }]
    capabilities: [{ name: 'EnableServerless' }]
    backupPolicy: { type: 'Continuous', continuousModeProperties: { tier: 'Continuous30Days' } }
    disableLocalAuth: true
    publicNetworkAccess: publicAccess
  }
}
resource history 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-05-15' = {
  parent: cosmos
  name: 'ChatHistory'
  properties: { resource: { id: 'ChatHistory' } }
}
var containers = [
  { name: 'sessions', partition: '/userId' }
  { name: 'messages', partition: '/sessionId' }
]
resource historyContainers 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-05-15' = [
  for item in containers: {
    parent: history
    name: item.name
    properties: {
      resource: {
        id: item.name
        partitionKey: { paths: [item.partition], kind: 'Hash', version: 2 }
        defaultTtl: 2592000
      }
    }
  }
]

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stchat${suffix}'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_${storageReplicationType}' }
  identity: { type: 'SystemAssigned' }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    publicNetworkAccess: publicAccess
  }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: storage
  name: 'default'
  properties: {
    isVersioningEnabled: true
    deleteRetentionPolicy: { enabled: true, days: 7 }
    containerDeleteRetentionPolicy: { enabled: true, days: 7 }
  }
}
resource blobContainers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [
  for container in ['documents', 'processed', 'embeddings']: {
    parent: blobs
    name: container
    properties: { publicAccess: 'None' }
  }
]

resource generated 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = if (!empty(documentExportAudience)) {
  parent: blobs
  name: 'generated-documents'
  properties: { publicAccess: 'None' }
}

resource vault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-chat-${suffix}'
  location: location
  tags: tags
  properties: {
    tenantId: tenant().tenantId
    sku: { name: 'standard', family: 'A' }
    enablePurgeProtection: true
    enableRbacAuthorization: true
    publicNetworkAccess: publicAccess
    accessPolicies: []
  }
}
module safetyAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = if (enableContentSafety) {
  name: 'avm-${uniqueString(deployment().name, 'safety-chat-${suffix}', 'safety')}'
  params: {
    disableLocalAuth: true
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: publicAccess
    name: 'safety-chat-${suffix}'
    location: location
    tags: tags
    kind: 'ContentSafety'
    managedIdentities: {
      systemAssigned: true
    }
    sku: 'S0'
    customSubDomainName: 'safety-chat-${suffix}'
    enableTelemetry: enableAvmTelemetry
  }
}

resource safety 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = if (enableContentSafety) {
  name: 'safety-chat-${suffix}'
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-chat-${suffix}'
  location: location
  tags: tags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: logRetentionDays }
}
resource insights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: 'appi-chat-${suffix}'
  location: location
  kind: 'web'
  tags: tags
  properties: { Application_Type: 'web', WorkspaceResourceId: workspace!.id }
}

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: 'asp-chat-${suffix}'
  location: location
  tags: tags
  kind: 'linux'
  sku: { name: appServiceSku }
  properties: { reserved: true }
}
resource app 'Microsoft.Web/sites@2023-12-01' = {
  name: 'app-chat-${suffix}'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    publicNetworkAccess: publicAccess
    virtualNetworkSubnetId: enablePrivateEndpoints ? '${vnet!.id}/subnets/${subnetName}' : null
    siteConfig: {
      linuxFxVersion: 'PYTHON|3.11'
      alwaysOn: !contains(['F1', 'D1'], toUpper(appServiceSku))
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      healthCheckPath: '/health'
      appCommandLine: 'gunicorn --bind=0.0.0.0:8000 app:app'
      cors: { allowedOrigins: allowedOrigins }
      ipSecurityRestrictionsDefaultAction: 'Deny'
      scmIpSecurityRestrictionsUseMain: true
      ipSecurityRestrictions: [
        for (cidr, i) in allowedIpAddresses: {
          name: 'trusted-${i}'
          priority: 100 + i
          action: 'Allow'
          ipAddress: cidr
        }
      ]
      appSettings: concat(
        [
          { name: 'AZURE_OPENAI_ENDPOINT', value: openai.properties.endpoint }
          { name: 'AZURE_OPENAI_API_VERSION', value: 'v1' }
          { name: 'AZURE_OPENAI_MODEL_NAME', value: chatModel.name }
          { name: 'AZURE_OPENAI_DEPLOYMENT_NAME', value: models[0].name }
          { name: 'AZURE_OPENAI_EMBEDDING_DEPLOYMENT', value: models[1].name }
          { name: 'AZURE_SEARCH_ENDPOINT', value: 'https://${search.name}.search.windows.net' }
          { name: 'AZURE_SEARCH_INDEX_NAME', value: 'documents' }
          { name: 'COSMOS_DB_ENDPOINT', value: cosmos.properties.documentEndpoint }
          { name: 'COSMOS_DB_DATABASE_NAME', value: history.name }
          { name: 'COSMOS_DB_SESSIONS_CONTAINER', value: historyContainers[0].name }
          { name: 'COSMOS_DB_MESSAGES_CONTAINER', value: historyContainers[1].name }
          { name: 'AZURE_STORAGE_ACCOUNT_NAME', value: storage.name }
          { name: 'AZURE_STORAGE_CONTAINER_NAME', value: blobContainers[0].name }
          { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
          { name: 'ENABLE_ORYX_BUILD', value: 'true' }
        ],
        !empty(documentExportAudience)
          ? [
              { name: 'DOCUMENT_EXPORT_AUDIENCE', value: documentExportAudience }
              { name: 'DOCUMENT_EXPORT_TENANT_ID', value: tenant().tenantId }
              { name: 'DOCUMENT_EXPORT_CONTAINER', value: generated!.name }
              { name: 'DOCUMENT_EXPORT_BLOB_ENDPOINT', value: storage.properties.primaryEndpoints.blob }
              { name: 'DOCUMENT_EXPORT_MODEL_VERSION', value: chatModel.version }
            ]
          : [],
        enableContentSafety
          ? [
              { name: 'AZURE_CONTENT_SAFETY_ENDPOINT', value: safety!.properties.endpoint }
              { name: 'ENABLE_CONTENT_SAFETY', value: 'true' }
            ]
          : [],
        enableMonitoring
          ? [
              { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: insights!.properties.ConnectionString }
            ]
          : []
      )
    }
  }
  dependsOn: [
    openaiAvm
    safetyAvm
  ]
}

module access '../bicep/./workload-access.bicep' = {
  name: 'chat-resource-access'
  params: {
    appPrincipal: app.identity.principalId
    searchName: search.name
    storageName: storage.name
    exportContainerName: !empty(documentExportAudience) ? generated!.name : ''
    openaiName: openai.name
    cosmosName: cosmos.name
    safetyName: enableContentSafety ? safety!.name : ''
  }
  dependsOn: [
    openaiAvm
    safetyAvm
  ]
}

var endpointTargets = [
  { id: openai.id, group: 'account', zone: 'privatelink.openai.azure.com', name: 'openai' }
  { id: search.id, group: 'searchService', zone: 'privatelink.search.windows.net', name: 'search' }
  { id: cosmos.id, group: 'Sql', zone: 'privatelink.documents.azure.com', name: 'cosmos' }
  { id: storage.id, group: 'blob', zone: 'privatelink.blob.${environment().suffixes.storage}', name: 'blob' }
  { id: vault.id, group: 'vault', zone: 'privatelink.vaultcore.azure.net', name: 'vault' }
  { id: app.id, group: 'sites', zone: 'privatelink.azurewebsites.net', name: 'app' }
]
module privateEndpoints '../bicep/./private-endpoint.bicep' = [
  for target in endpointTargets: if (enablePrivateEndpoints) {
    name: 'chat-pe-${target.name}'
    params: {
      location: location
      tags: tags
      workloadId: target.id
      endpointName: 'pe-${target.name}-${suffix}'
      vnetId: vnet!.id
      subnetId: '${vnet!.id}/subnets/${endpointSubnetName}'
      groupId: target.group
      zoneName: target.zone
    }
  }
]
module safetyEndpoint '../bicep/./private-endpoint.bicep' = if (enablePrivateEndpoints && enableContentSafety) {
  name: 'chat-pe-safety'
  params: {
    location: location
    tags: tags
    workloadId: safety!.id
    endpointName: 'pe-safety-${suffix}'
    vnetId: vnet!.id
    subnetId: '${vnet!.id}/subnets/${endpointSubnetName}'
    groupId: 'account'
    zoneName: 'privatelink.cognitiveservices.azure.com'
  }
  dependsOn: [
    safetyAvm
  ]
}

var diagnosticLogs = [{ categoryGroup: 'allLogs', enabled: true }]
resource appDiagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: app
  name: 'chat-app'
  properties: {
    workspaceId: workspace!.id
    logs: [
      for category in ['AppServiceHTTPLogs', 'AppServiceConsoleLogs', 'AppServiceAppLogs']: {
        category: category
        enabled: true
      }
    ]
  }
}
resource aiDiagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: openai
  name: 'chat-openai'
  properties: { workspaceId: workspace!.id, logs: diagnosticLogs }
  dependsOn: [
    openaiAvm
  ]
}
resource searchDiagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: search
  name: 'chat-search'
  properties: { workspaceId: workspace!.id, logs: diagnosticLogs }
}

resource cosmosDiagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: cosmos
  name: 'chat-cosmos'
  properties: { workspaceId: workspace!.id, logs: [{ category: 'DataPlaneRequests', enabled: true }] }
}
resource vaultDiagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: vault
  name: 'chat-vault'
  properties: { workspaceId: workspace!.id, logs: [{ category: 'AuditEvent', enabled: true }] }
}
resource blobDiagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: blobs
  name: 'chat-blobs'
  properties: {
    workspaceId: workspace!.id
    logs: [for category in ['StorageRead', 'StorageWrite', 'StorageDelete']: { category: category, enabled: true }]
  }
}

output appHostname string = app.properties.defaultHostName
