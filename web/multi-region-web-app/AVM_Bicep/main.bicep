@description('Prefix for all resource names')
param resourcePrefix string = 'multiregionweb'

@description('Primary Azure region')
param primaryLocation string = 'eastus'

@description('Secondary Azure region')
param secondaryLocation string = 'westus2'

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Production'
  Project: 'MultiRegionWebApp'
  ManagedBy: 'Bicep'
  Owner: 'Platform-Team'
}

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Traffic Manager profile name')
param trafficManagerProfileName string = 'tm-multiregionweb-prod'

@description('Traffic Manager DNS relative name')
param trafficManagerDnsName string = 'tm-multiregionweb-prod'

@description('Traffic Manager DNS TTL')
param trafficManagerTtl int = 30

@description('SQL Server administrator username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL Server administrator password')
@secure()
param sqlAdminPassword string

@description('Azure AD admin login for SQL Server')
param sqlAadAdminLogin string

@description('Azure AD admin object ID for SQL Server')
param sqlAadAdminObjectId string

@description('Database name')
param databaseName string = 'AppDatabase'

@description('Maximum database size in GB')
param databaseMaxSizeGB int = 2

@description('Database SKU')
@allowed([
  'Basic'
  'S0'
  'S1'
  'S2'
  'S3'
  'P1'
  'P2'
  'P4'
])
param databaseSku string = 'S0'

@description('Enable zone redundancy for regional databases')
param databaseZoneRedundant bool = false

@description('App Service SKU')
@allowed([
  'B1'
  'B2'
  'B3'
  'S1'
  'S2'
  'S3'
  'P1v2'
  'P2v2'
  'P3v2'
])
param appServiceSku string = 'S1'

@description('Enable Always On for regional web apps')
param appServiceAlwaysOn bool = true

@description('.NET version for the web apps')
@allowed([
  '6.0'
  '7.0'
  '8.0'
  '10.0'
])
param dotnetVersion string = '10.0'

@description('Application environment')
@allowed([
  'Development'
  'Staging'
  'Production'
])
param environment string = 'Production'

@description('Health check path')
param healthCheckPath string = '/health'

@description('Enable staging slots in both regions')
param enableStagingSlot bool = true

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var uniqueSuffix = uniqueString(resourceGroup().id)
var regions = [
  {
    role: 'primary'
    location: primaryLocation
    priority: 1
  }
  {
    role: 'secondary'
    location: secondaryLocation
    priority: 2
  }
]

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: '${resourcePrefix}-law-${uniqueSuffix}'
  location: primaryLocation
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource trafficManager 'Microsoft.Network/trafficmanagerprofiles@2022-04-01' = {
  name: trafficManagerProfileName
  location: 'global'
  tags: tags
  properties: {
    profileStatus: 'Enabled'
    trafficRoutingMethod: 'Priority'
    dnsConfig: {
      relativeName: trafficManagerDnsName
      ttl: trafficManagerTtl
    }
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: healthCheckPath
      intervalInSeconds: 30
      timeoutInSeconds: 10
      toleratedNumberOfFailures: 3
    }
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = [
  for region in regions: {
    name: '${resourcePrefix}-${region.role}-ai-${uniqueSuffix}'
    location: region.location
    kind: 'web'
    tags: union(tags, {
      RegionRole: region.role
    })
    properties: {
      Application_Type: 'web'
      WorkspaceResourceId: logAnalytics.id
    }
  }
]

resource keyVaults 'Microsoft.KeyVault/vaults@2023-02-01' = [
  for region in regions: {
    name: take(replace('${resourcePrefix}${region.role}kv${uniqueSuffix}', '-', ''), 24)
    location: region.location
    tags: union(tags, {
      RegionRole: region.role
    })
    properties: {
      sku: {
        family: 'A'
        name: 'standard'
      }
      tenantId: subscription().tenantId
      enableSoftDelete: true
      softDeleteRetentionInDays: 7
      enablePurgeProtection: false
      accessPolicies: []
    }
  }
]

resource sqlServers 'Microsoft.Sql/servers@2023-05-01-preview' = [
  for region in regions: {
    name: take(replace('${resourcePrefix}-${region.role}-sql-${uniqueSuffix}', '-', ''), 63)
    location: region.location
    tags: union(tags, {
      RegionRole: region.role
    })
    properties: {
      administratorLogin: sqlAdminUsername
      administratorLoginPassword: sqlAdminPassword
      version: '12.0'
      minimalTlsVersion: '1.2'
      administrators: {
        administratorType: 'ActiveDirectory'
        principalType: 'User'
        login: sqlAadAdminLogin
        sid: sqlAadAdminObjectId
        tenantId: subscription().tenantId
        azureADOnlyAuthentication: false
      }
    }
  }
]

resource sqlFirewallRules 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = [
  for (region, i) in regions: {
    parent: sqlServers[i]
    name: 'AllowAzureServices'
    properties: {
      startIpAddress: '0.0.0.0'
      endIpAddress: '0.0.0.0'
    }
  }
]

resource sqlDatabases 'Microsoft.Sql/servers/databases@2023-05-01-preview' = [
  for (region, i) in regions: {
    parent: sqlServers[i]
    name: databaseName
    location: region.location
    tags: union(tags, {
      RegionRole: region.role
    })
    sku: {
      name: databaseSku
    }
    properties: {
      collation: 'SQL_Latin1_General_CP1_CI_AS'
      maxSizeBytes: databaseMaxSizeGB * 1024 * 1024 * 1024
      zoneRedundant: databaseZoneRedundant
    }
  }
]

resource appServicePlans 'Microsoft.Web/serverfarms@2023-01-01' = [
  for region in regions: {
    name: '${resourcePrefix}-${region.role}-asp-${uniqueSuffix}'
    location: region.location
    tags: union(tags, {
      RegionRole: region.role
    })
    sku: {
      name: appServiceSku
    }
    kind: 'linux'
    properties: {
      reserved: true
    }
  }
]

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module webAppsAvm 'br/public:avm/res/web/site:0.24.1' = [
  for (region, i) in regions: {
    name: 'avm-${uniqueString(deployment().name, '${resourcePrefix}-${region.role}-app-${uniqueSuffix}', 'webApps')}'
    params: {
      serverFarmResourceId: appServicePlans[i].id
      kind: 'app,linux'
      clientAffinityProxyEnabled: false
      clientCertMode: 'Required'
      name: '${resourcePrefix}-${region.role}-app-${uniqueSuffix}'
      location: region.location
      tags: union(tags, {
        RegionRole: region.role
      })
      managedIdentities: {
        systemAssigned: true
      }
      httpsOnly: true
      siteConfig: {
        alwaysOn: appServiceAlwaysOn
        linuxFxVersion: 'DOTNETCORE|${dotnetVersion}'
        healthCheckPath: healthCheckPath
        appSettings: [
          {
            name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
            value: appInsights[i].properties.InstrumentationKey
          }
          {
            name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
            value: appInsights[i].properties.ConnectionString
          }
          {
            name: 'ApplicationInsightsAgent_EXTENSION_VERSION'
            value: '~3'
          }
          {
            name: 'ASPNETCORE_ENVIRONMENT'
            value: environment
          }
          {
            name: 'REGION_ROLE'
            value: region.role
          }
          {
            name: 'KEY_VAULT_URI'
            value: keyVaults[i].properties.vaultUri
          }
        ]
      }
      enableTelemetry: enableAvmTelemetry
    }
  }
]

resource webApps 'Microsoft.Web/sites@2023-01-01' existing = [
  for (region, i) in regions: {
    name: '${resourcePrefix}-${region.role}-app-${uniqueSuffix}'
  }
]

resource trafficManagerEndpoints 'Microsoft.Network/trafficmanagerprofiles/azureEndpoints@2022-04-01' = [
  for (region, i) in regions: {
    parent: trafficManager
    name: '${region.role}-web-endpoint'
    properties: {
      targetResourceId: webApps[i].id
      endpointStatus: 'Enabled'
      priority: region.priority
      weight: 100
      alwaysServe: 'Disabled'
    }
    dependsOn: [
      webAppsAvm
    ]
  }
]

resource stagingSlots 'Microsoft.Web/sites/slots@2023-01-01' = [
  for (region, i) in regions: if (enableStagingSlot) {
    name: '${webApps[i].name}/staging'
    location: region.location
    kind: 'app,linux'
    identity: {
      type: 'SystemAssigned'
    }
    tags: union(tags, {
      RegionRole: region.role
      Slot: 'staging'
    })
    properties: {
      serverFarmId: appServicePlans[i].id
      httpsOnly: true
      siteConfig: {
        alwaysOn: appServiceAlwaysOn
        linuxFxVersion: 'DOTNETCORE|${dotnetVersion}'
        appSettings: [
          {
            name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
            value: appInsights[i].properties.InstrumentationKey
          }
          {
            name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
            value: appInsights[i].properties.ConnectionString
          }
          {
            name: 'ApplicationInsightsAgent_EXTENSION_VERSION'
            value: '~3'
          }
          {
            name: 'ASPNETCORE_ENVIRONMENT'
            value: 'Staging'
          }
          {
            name: 'REGION_ROLE'
            value: region.role
          }
        ]
      }
    }
    dependsOn: [
      webAppsAvm
    ]
  }
]

output trafficManagerFqdn string = trafficManager.properties.dnsConfig.fqdn
output regionalWebApps object = {
  '${regions[0].role}': webApps[0].name
  '${regions[1].role}': webApps[1].name
}
output regionalWebAppUrls object = {
  '${regions[0].role}': 'https://${webApps[0].properties.defaultHostName}'
  '${regions[1].role}': 'https://${webApps[1].properties.defaultHostName}'
}
output regionalSqlServers object = {
  '${regions[0].role}': sqlServers[0].properties.fullyQualifiedDomainName
  '${regions[1].role}': sqlServers[1].properties.fullyQualifiedDomainName
}
