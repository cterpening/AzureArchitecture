@minLength(3)
@maxLength(15)
param namePrefix string
param bootstrapVaultName string
@secure()
param mysqlAdminPassword string
param adminEmail string
param owner string
param costCenter string
param adminUser string = 'siteowner'
param routeAllTrafficViaVnet bool = false
param location string = resourceGroup().location
param imageTag string = '8.4_20261119.5.tuxprod'
param networkCidr string = '10.40.0.0/24'
param siteEnabled bool = false
@minValue(1)
@maxValue(30)
param workerCount int = 1
param enableDatabaseHa bool = false
param enableFrontDoor bool = false
param edgeAdminCidrs string[] = []
@minValue(1)
@maxValue(35)
param backupRetentionDays int = 7
param environmentName string = 'dev'
param dataClassification string = 'Internal'
param tags object = {}
param logAnalyticsWorkspaceId string = ''

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var labels = union(tags, {
  ManagedBy: 'Bicep'
  Workload: 'WordPress'
  Environment: environmentName
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
})
var subnetLength = int(last(split(networkCidr, '/'))) + 1

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${namePrefix}'
  location: location
  tags: labels
  properties: {
    addressSpace: { addressPrefixes: [networkCidr] }
    subnets: [
      {
        name: 'app-integration'
        properties: {
          addressPrefix: cidrSubnet(networkCidr, subnetLength, 0)
          delegations: [{ name: 'app-service', properties: { serviceName: 'Microsoft.Web/serverFarms' } }]
        }
      }
      {
        name: 'private-endpoints'
        properties: {
          addressPrefix: cidrSubnet(networkCidr, subnetLength, 1)
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
    ]
  }
}
resource mysql 'Microsoft.DBforMySQL/flexibleServers@2024-12-30' = {
  name: 'mysql-${namePrefix}'
  location: location
  tags: labels
  sku: { name: 'Standard_D2ds_v4', tier: 'GeneralPurpose' }
  properties: {
    administratorLogin: 'wpbootstrap'
    administratorLoginPassword: mysqlAdminPassword
    version: '8.4'
    network: { publicNetworkAccess: 'Disabled' }
    backup: { backupRetentionDays: backupRetentionDays, geoRedundantBackup: 'Disabled' }
    highAvailability: { mode: enableDatabaseHa ? 'SameZone' : 'Disabled' }
    storage: { storageSizeGB: 32 }
  }
}
resource db 'Microsoft.DBforMySQL/flexibleServers/databases@2024-12-30' = {
  parent: mysql
  name: 'wordpress'
  properties: { charset: 'utf8mb4', collation: 'utf8mb4_unicode_ci' }
}
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${namePrefix}'
  location: location
  tags: labels
}
module bootstrapRole '../bicep/./secret-access.bicep' = {
  name: 'wordpress-secret-access'
  params: { vaultName: bootstrapVaultName, principalId: identity.properties.principalId }
}
resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: 'asp-${namePrefix}'
  location: location
  kind: 'linux'
  tags: labels
  sku: { name: 'P1v3', capacity: workerCount }
  properties: { reserved: true }
}

resource profile 'Microsoft.Cdn/profiles@2024-09-01' = if (enableFrontDoor) {
  name: 'afd-${namePrefix}'
  tags: labels
  location: 'global'
  sku: { name: 'Premium_AzureFrontDoor' }
  properties: {}
}
resource edge 'Microsoft.Cdn/profiles/afdEndpoints@2024-09-01' = if (enableFrontDoor) {
  parent: profile
  name: 'wp-${namePrefix}'
  tags: labels
  location: 'global'
  properties: { enabledState: 'Enabled' }
}
var settings = union(
  loadJsonContent('../bicep/../wordpress-settings.json'),
  {
    DATABASE_HOST: mysql.properties.fullyQualifiedDomainName
    DATABASE_PASSWORD: '@Microsoft.KeyVault(VaultName=${bootstrapVaultName};SecretName=wordpress-db-password)'
    WORDPRESS_ADMIN_PASSWORD: '@Microsoft.KeyVault(VaultName=${bootstrapVaultName};SecretName=wordpress-admin-password)'
    WORDPRESS_ADMIN_EMAIL: adminEmail
    WORDPRESS_ADMIN_USER: adminUser
  },
  enableFrontDoor ? { AFD_ENABLED: 'true', AFD_ENDPOINT: edge!.properties.hostName } : {}
)
// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module appAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, 'app-${namePrefix}', 'app')}'
  params: {
    serverFarmResourceId: plan.id
    virtualNetworkSubnetResourceId: '${vnet.id}/subnets/app-integration'
    keyVaultAccessIdentityResourceId: identity.id
    kind: 'app,linux,container'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: 'app-${namePrefix}'
    location: location
    tags: labels
    managedIdentities: {
      userAssignedResourceIds: [
        identity.id
      ]
    }
    enabled: siteEnabled
    httpsOnly: true
    publicNetworkAccess: 'Disabled'
    siteConfig: {
      alwaysOn: true
      vnetRouteAllEnabled: routeAllTrafficViaVnet
      linuxFxVersion: 'DOCKER|mcr.microsoft.com/appsvc/wordpress-debian-php:${imageTag}'
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      appSettings: map(items(settings), setting => { name: setting.key, value: setting.value })
    }
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    db
    bootstrapRole
  ]
}

resource app 'Microsoft.Web/sites@2023-12-01' existing = {
  name: 'app-${namePrefix}'
}
resource ftpPolicy 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2023-12-01' = {
  parent: app
  name: 'ftp'
  properties: { allow: false }
  dependsOn: [
    appAvm
  ]
}
resource scmPolicy 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2023-12-01' = {
  parent: app
  name: 'scm'
  properties: { allow: false }
  dependsOn: [
    appAvm
  ]
}
var links = [
  { service: 'mysql', zone: 'privatelink.mysql.database.azure.com', groupId: 'mysqlServer', target: mysql.id }
  { service: 'app', zone: 'privatelink.azurewebsites.net', groupId: 'sites', target: app.id }
]
module privateEndpoints '../bicep/./private-endpoint.bicep' = [
  for link in links: {
    name: 'wordpress-private-${link.service}'
    params: {
      name: 'pe-${namePrefix}-${link.service}'
      location: location
      tags: labels
      vnetId: vnet.id
      zoneName: link.zone
      groupId: link.groupId
      targetId: link.target
    }
  }
]
module routing '../bicep/./edge.bicep' = if (enableFrontDoor) {
  name: 'wordpress-edge-routing'
  params: {
    namePrefix: namePrefix
    tags: labels
    location: location
    appId: app.id
    appHostname: app.properties.defaultHostName
    profileName: profile!.name
    endpointName: edge!.name
    adminCidrs: edgeAdminCidrs
  }
  dependsOn: [
    appAvm
  ]
}
resource diagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: 'wordpress-site'
  scope: app
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { category: 'AppServiceHTTPLogs', enabled: true }
      { category: 'AppServiceConsoleLogs', enabled: true }
    ]
  }
  dependsOn: [
    appAvm
  ]
}
output appHostname string = app.properties.defaultHostName
output mysqlHostname string = mysql.properties.fullyQualifiedDomainName
output edgeHostname string = enableFrontDoor ? edge!.properties.hostName : ''
