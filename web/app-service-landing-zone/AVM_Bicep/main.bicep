// =============================================================================
// Azure App Service Landing Zone
// =============================================================================

@minLength(2)
@maxLength(12)
param projectName string
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
param resourceSuffix string = ''
param owner string = 'Web-Team'
param costCenter string = 'Engineering'
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
param appServiceSku string = 'P1v3'
param vnetAddressSpace string = '10.30.0.0/16'
param appSubnetPrefix string = '10.30.1.0/24'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)
var aspName = 'asp-${projectName}-${environment}-${shortSuffix}'
var appName = 'app-${projectName}-${environment}-${shortSuffix}'
var kvName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var appiName = 'appi-${projectName}-${environment}-${shortSuffix}'
var idName = 'id-${projectName}-${environment}-${shortSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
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

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appiName
  location: location
  kind: 'web'
  tags: commonTags
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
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

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-app'
        properties: {
          addressPrefix: appSubnetPrefix
          delegations: [
            {
              name: 'app-service'
              properties: {
                serviceName: 'Microsoft.Web/serverFarms'
              }
            }
          ]
        }
      }
    ]
  }
}

resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: aspName
  location: location
  tags: commonTags
  kind: 'linux'
  sku: {
    name: appServiceSku
  }
  properties: {
    reserved: true
  }
}

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module webAppAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, appName, 'webApp')}'
  params: {
    serverFarmResourceId: appServicePlan.id
    virtualNetworkSubnetResourceId: '${vnet.id}/subnets/snet-app'
    kind: 'app'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: appName
    location: location
    tags: commonTags
    managedIdentities: {
      userAssignedResourceIds: [
        identity.id
      ]
    }
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'NODE|24-lts'
      appSettings: [
        {
          name: 'KEY_VAULT_URI'
          value: keyVault.properties.vaultUri
        }
        {
          name: 'AZURE_CLIENT_ID'
          value: identity.properties.clientId
        }
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: appInsights.properties.InstrumentationKey
        }
      ]
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource webApp 'Microsoft.Web/sites@2023-01-01' existing = {
  name: appName
}

output appServiceUrl string = 'https://${webApp.properties.defaultHostName}'
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
