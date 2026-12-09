targetScope = 'resourceGroup'

@minLength(5)
@maxLength(12)
@description('Globally unique lowercase alphanumeric prefix beginning with a letter.')
param prefix string
@description('Client ID of the single-tenant Entra API registration issuing v2 access tokens.')
param apiAudience string
param location string = 'eastus2'
param enableMonitoring bool = true
param enableHighAvailability bool = true
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(
  {
    Workload: 'sql-write-through'
    Environment: 'dev'
    DataClassification: 'Internal'
    Owner: 'platform-team'
    CostCenter: 'unassigned'
    ManagedBy: 'Bicep'
  },
  tags
)
param sqlAdminGroupName string
@minLength(36)
@maxLength(36)
param sqlAdminGroupId string

// The SQL module writes the Default connection policy. Set connectionPolicy to the deployed value when adopting an existing server with a custom policy. A separate original auditing configuration stays in control.
module sqlAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, '${prefix}-sql', 'sql')}'
  params: {
    auditSettings: {}
    name: '${prefix}-sql'
    location: location
    tags: commonTags
    publicNetworkAccess: 'Disabled'
    minimalTlsVersion: '1.2'
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'Group'
      login: sqlAdminGroupName
      sid: sqlAdminGroupId
      tenantId: tenant().tenantId
      azureADOnlyAuthentication: true
    }
    enableTelemetry: enableAvmTelemetry
    connectionPolicy: 'Proxy'
  }
}

resource sql 'Microsoft.Sql/servers@2023-08-01' existing = {
  name: '${prefix}-sql'
}

resource db 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sql
  name: 'catalog'
  location: location
  tags: commonTags
  sku: { name: 'S0', tier: 'Standard' }
  properties: { requestedBackupStorageRedundancy: 'Local' }
  dependsOn: [
    sqlAvm
  ]
}
module redisAvm 'br/public:avm/res/cache/redis-enterprise:0.6.0' = {
  name: 'avm-${uniqueString(deployment().name, '${prefix}-redis', 'redis')}'
  params: {
    name: '${prefix}-redis'
    location: location
    tags: commonTags
    skuName: 'Balanced_B3'
    highAvailability: enableHighAvailability ? 'Enabled' : 'Disabled'
    publicNetworkAccess: 'Disabled'
    minimumTlsVersion: '1.2'
    enableTelemetry: enableAvmTelemetry
    database: {
      name: 'default'
      clientProtocol: 'Encrypted'
      clusteringPolicy: 'EnterpriseCluster'
      evictionPolicy: 'VolatileLRU'
      accessKeysAuthentication: 'Disabled'
      port: 10000
    }
    availabilityZones: []
  }
}

resource redis 'Microsoft.Cache/redisEnterprise@2025-07-01' existing = {
  name: '${prefix}-redis'
}
resource redisDb 'Microsoft.Cache/redisEnterprise/databases@2025-07-01' existing = {
  parent: redis
  name: 'default'
}
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: '${prefix}-vnet'
  location: location
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: ['10.73.0.0/16'] }
    subnets: [
      {
        name: 'apps'
        properties: {
          addressPrefix: '10.73.1.0/26'
          delegations: [{ name: 'apps', properties: { serviceName: 'Microsoft.Web/serverFarms' } }]
        }
      }
      { name: 'endpoints', properties: { addressPrefix: '10.73.2.0/27', privateEndpointNetworkPolicies: 'Disabled' } }
    ]
  }
}
var privateServices = [
  // Published private endpoint zone for this commercial Azure deployment.
  #disable-next-line no-hardcoded-env-urls
  { name: 'sql', id: sql.id, group: 'sqlServer', zone: 'privatelink.database.windows.net' }
  { name: 'worker', id: worker.id, group: 'sites', zone: 'privatelink.azurewebsites.net' }
  { name: 'redis', id: redis.id, group: 'redisEnterprise', zone: 'privatelink.redis.azure.net' }
]
resource zones 'Microsoft.Network/privateDnsZones@2024-06-01' = [
  for s in privateServices: {
    name: s.zone
    location: 'global'
    tags: commonTags
  }
]
resource links 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = [
  for (s, i) in privateServices: {
    parent: zones[i]
    name: 'cache-vnet'
    location: 'global'
    tags: commonTags
    properties: { virtualNetwork: { id: vnet.id }, registrationEnabled: false }
  }
]
resource endpoints 'Microsoft.Network/privateEndpoints@2024-05-01' = [
  for s in privateServices: {
    name: '${prefix}-${s.name}-pe'
    location: location
    tags: commonTags
    properties: {
      subnet: { id: '${vnet.id}/subnets/endpoints' }
      privateLinkServiceConnections: [{ name: s.name, properties: { privateLinkServiceId: s.id, groupIds: [s.group] } }]
    }
    dependsOn: [redisDb, redisAvm]
  }
]
resource zoneGroups 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = [
  for (s, i) in privateServices: {
    parent: endpoints[i]
    name: 'default'
    properties: { privateDnsZoneConfigs: [{ name: s.name, properties: { privateDnsZoneId: zones[i].id } }] }
  }
]
resource hostStorage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: '${prefix}host'
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: '${prefix}-logs'
  location: location
  tags: commonTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource insights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: '${prefix}-insights'
  location: location
  tags: commonTags
  kind: 'web'
  properties: { Application_Type: 'web', WorkspaceResourceId: workspace!.id }
}
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${prefix}-plan'
  location: location
  tags: commonTags
  kind: 'linux'
  sku: { name: 'S1', tier: 'Standard', capacity: 1 }
  properties: { reserved: true }
}
var commonSettings = concat(
  [
    { name: 'REDIS_HOST', value: redis.properties.hostName }
    { name: 'SQL_HOST', value: sql.properties.fullyQualifiedDomainName }
    { name: 'TENANT_ID', value: tenant().tenantId }
    { name: 'API_AUDIENCE', value: apiAudience }
    { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
    { name: 'ENABLE_ORYX_BUILD', value: 'true' }
  ],
  enableMonitoring
    ? [{ name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: insights!.properties.ConnectionString }]
    : []
)
resource api 'Microsoft.Web/sites@2023-12-01' = {
  name: '${prefix}-api'
  location: location
  tags: commonTags
  kind: 'app,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    virtualNetworkSubnetId: '${vnet.id}/subnets/apps'
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
      ftpsState: 'Disabled'
      linuxFxVersion: 'PYTHON|3.12'
      appCommandLine: 'gunicorn --bind=0.0.0.0:8000 api:app'
      appSettings: concat(
        commonSettings,
        [{ name: 'COORDINATOR_URL', value: 'https://${worker.properties.defaultHostName}' }]
      )
    }
  }
  dependsOn: [
    sqlAvm

    redisAvm
  ]
}
resource worker 'Microsoft.Web/sites@2023-12-01' = {
  name: '${prefix}-worker'
  location: location
  tags: commonTags
  kind: 'functionapp,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    publicNetworkAccess: 'Disabled'
    serverFarmId: plan.id
    virtualNetworkSubnetId: '${vnet.id}/subnets/apps'
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
      ftpsState: 'Disabled'
      linuxFxVersion: 'PYTHON|3.12'
      appSettings: concat(commonSettings, [
        { name: 'FUNCTIONS_EXTENSION_VERSION', value: '~4' }
        { name: 'FUNCTIONS_WORKER_RUNTIME', value: 'python' }
        { name: 'AzureWebJobsStorage__accountName', value: hostStorage.name }
      ])
    }
  }
  dependsOn: [
    sqlAvm

    redisAvm
  ]
}
resource hostGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(hostStorage.id, worker.id, 'host-blob-owner')
  scope: hostStorage
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
    )
    principalId: worker.identity.principalId
    principalType: 'ServicePrincipal'
  }
}
resource redisApi 'Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01' = {
  parent: redisDb
  name: 'api'
  properties: { accessPolicyName: 'default', user: { objectId: api.identity.principalId } }
  dependsOn: [
    redisAvm
  ]
}
resource redisWorker 'Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01' = {
  parent: redisDb
  name: 'worker'
  properties: { accessPolicyName: 'default', user: { objectId: worker.identity.principalId } }
  dependsOn: [
    redisAvm
  ]
}
resource apiDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'workspace'
  scope: api
  properties: {
    workspaceId: workspace!.id
    metrics: [{ category: 'AllMetrics', enabled: true }]
    logs: [{ category: 'AppServiceConsoleLogs', enabled: true }]
  }
}

resource workerDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'workspace'
  scope: worker
  properties: {
    workspaceId: workspace!.id
    metrics: [{ category: 'AllMetrics', enabled: true }]
    logs: [{ category: 'FunctionAppLogs', enabled: true }]
  }
}

resource redisDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'workspace'
  scope: redis
  properties: {
    workspaceId: workspace!.id
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
  dependsOn: [
    redisAvm
  ]
}

resource sqlDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'workspace'
  scope: db
  properties: {
    workspaceId: workspace!.id
    metrics: [{ category: 'Basic', enabled: true }]
  }
}

output serviceNames object = { api: api.name, worker: worker.name, sql: sql.properties.fullyQualifiedDomainName }
output principalIds object = { api: api.identity.principalId, worker: worker.identity.principalId }
