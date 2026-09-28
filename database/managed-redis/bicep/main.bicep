@description('Project name (max 14 chars, lowercase alphanumeric).')
@maxLength(14)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('Redis cache capacity.')
param capacity int = 1

@description('CIDR for the virtual network.')
param vnetCidr string = '10.0.0.0/16'

@description('CIDR for the Redis private endpoint subnet.')
param redisSubnetCidr string = '10.0.1.0/24'

@description('Log Analytics retention in days.')
param logRetentionDays int = 30

@description('Resource owner.')
param owner string

@description('Cost center.')
param costCenter string

@description('Additional tags.')
param tags object = {}

var resourceSuffix = uniqueString(resourceGroup().id, projectName)
var commonTags = union({
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}, tags)

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${projectName}-${take(resourceSuffix, 6)}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-${projectName}-${take(resourceSuffix, 6)}'
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetCidr
      ]
    }
  }
}

resource redisSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-04-01' = {
  parent: vnet
  name: 'snet-redis'
  properties: {
    addressPrefix: redisSubnetCidr
    privateEndpointNetworkPolicies: 'Disabled'
  }
}

resource redisCache 'Microsoft.Cache/redis@2023-08-01' = {
  name: 'redis-${projectName}-${take(resourceSuffix, 6)}'
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    sku: {
      name: 'Premium'
      family: 'P'
      capacity: capacity
    }
    enableNonSslPort: false
    minimumTlsVersion: '1.2'
    redisVersion: '7'
    publicNetworkAccess: 'Disabled'
    redisConfiguration: {
      'maxmemory-policy': 'allkeys-lru'
    }
  }
}

resource privateEndpoint 'Microsoft.Network/privateEndpoints@2023-04-01' = {
  name: 'pe-redis-${projectName}-${take(resourceSuffix, 6)}'
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: redisSubnet.id
    }
    privateLinkServiceConnections: [
      {
        name: 'psc-redis'
        properties: {
          privateLinkServiceId: redisCache.id
          groupIds: [
            'redisCache'
          ]
        }
      }
    ]
  }
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-redis'
  scope: redisCache
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'ConnectedClientList'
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
output redisHostname string = redisCache.properties.hostName
output redisSslPort int = redisCache.properties.sslPort
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
