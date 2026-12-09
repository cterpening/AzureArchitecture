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

@description('Object ID of the Entra group which bootstraps the database.')
@minLength(36)
@maxLength(36)
param pgAdminObjectId string
param pgAdminGroupName string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(
  {
    Workload: 'cache-aside-postgres'
    Environment: 'dev'
    DataClassification: 'Internal'
    Owner: 'platform-team'
    CostCenter: 'unassigned'
    ManagedBy: 'Bicep'
  },
  tags
)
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
    database: {
      name: 'default'
      clientProtocol: 'Encrypted'
      clusteringPolicy: 'EnterpriseCluster'
      evictionPolicy: 'VolatileLRU'
      accessKeysAuthentication: 'Disabled'
      port: 10000
    }
    enableTelemetry: enableAvmTelemetry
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
  { name: 'postgres', id: pg.id, group: 'postgresqlServer', zone: 'privatelink.postgres.database.azure.com' }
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
    dependsOn: [redisAvm]
  }
]
resource zoneGroups 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = [
  for (s, i) in privateServices: {
    parent: endpoints[i]
    name: 'default'
    properties: { privateDnsZoneConfigs: [{ name: s.name, properties: { privateDnsZoneId: zones[i].id } }] }
  }
]
resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: '${prefix}-logs'
  location: location
  tags: commonTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${prefix}-plan'
  location: location
  tags: commonTags
  kind: 'linux'
  sku: { name: 'S1', tier: 'Standard', capacity: 1 }
  properties: { reserved: true }
}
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
      appSettings: [
        { name: 'TENANT_ID', value: tenant().tenantId }
        { name: 'API_AUDIENCE', value: apiAudience }
        { name: 'REDIS_HOST', value: redis.properties.hostName }
        { name: 'PGHOST', value: pg.properties.fullyQualifiedDomainName }
        { name: 'PGDATABASE', value: db.name }
        { name: 'PGUSER', value: '${prefix}-api' }
        { name: 'SCM_DO_BUILD_DURING_DEPLOYMENT', value: 'true' }
        { name: 'ENABLE_ORYX_BUILD', value: 'true' }
      ]
    }
  }
  dependsOn: [
    redisAvm
  ]
}
resource redisApi 'Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01' = {
  parent: redisDb
  name: 'api'
  properties: { accessPolicyName: 'default', user: { objectId: api.identity.principalId } }
  dependsOn: [redisAvm]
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

resource pg 'Microsoft.DBforPostgreSQL/flexibleServers@2024-08-01' = {
  name: '${prefix}-pg'
  location: location
  tags: commonTags
  sku: { name: 'Standard_D2ds_v5', tier: 'GeneralPurpose' }
  properties: {
    version: '17'
    createMode: 'Create'
    authConfig: { activeDirectoryAuth: 'Enabled', passwordAuth: 'Disabled', tenantId: tenant().tenantId }
    storage: { storageSizeGB: 32 }
    backup: { backupRetentionDays: 7, geoRedundantBackup: 'Disabled' }
    network: { publicNetworkAccess: 'Disabled' }
    highAvailability: { mode: enableHighAvailability ? 'ZoneRedundant' : 'Disabled' }
  }
}
resource admin 'Microsoft.DBforPostgreSQL/flexibleServers/administrators@2024-08-01' = {
  name: pgAdminObjectId
  parent: pg
  properties: { principalType: 'Group', principalName: pgAdminGroupName, tenantId: tenant().tenantId }
}
resource db 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2024-08-01' = {
  parent: pg
  name: 'catalog'
  properties: { charset: 'UTF8', collation: 'en_US.utf8' }
}
resource pgDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'workspace'
  scope: pg
  properties: {
    workspaceId: workspace!.id
    metrics: [{ category: 'AllMetrics', enabled: true }]
    logs: [{ category: 'PostgreSQLLogs', enabled: true }]
  }
}
output webAppName string = api.name
output appObjectId string = api.identity.principalId
output postgresHost string = pg.properties.fullyQualifiedDomainName
