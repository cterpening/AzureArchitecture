// Basic Web Application on Azure
// This Bicep template deploys a simple web application using Azure App Service,
// Azure SQL Database, Application Insights, and Key Vault.

@description('Prefix for all resource names')
param resourcePrefix string = 'basicweb'

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Development'
  Project: 'BasicWebApp'
  ManagedBy: 'Bicep'
}

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('SQL Server administrator username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL Server administrator password')
@secure()
param sqlAdminPassword string

@description('Azure AD admin login name for SQL Server')
param sqlAadAdminLogin string

@description('Azure AD admin object ID for SQL Server')
param sqlAadAdminObjectId string

@description('Name of the SQL database')
param databaseName string = 'AppDatabase'

@description('Maximum size of the database in GB')
param databaseMaxSizeGB int = 2

@description('SKU for the SQL database')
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

@description('Enable zone redundancy for the database')
param databaseZoneRedundant bool = false

@description('SKU for the App Service Plan')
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
param appServiceSku string = 'B1'

@description('Enable Always On for App Service')
param appServiceAlwaysOn bool = false

@description('.NET version for the App Service')
@allowed([
  '6.0'
  '7.0'
  '8.0'
  '10.0'
])
param dotnetVersion string = '10.0'

@description('Environment name')
@allowed([
  'Development'
  'Staging'
  'Production'
])
param environment string = 'Development'

@description('Health check endpoint path')
param healthCheckPath string = '/health'

@description('Enable staging deployment slot')
param enableStagingSlot bool = false

@description('Optional versionless Key Vault secret URI containing the production application SQL connection string.')
param productionSqlSecretUri string = ''

@description('Optional versionless Key Vault secret URI containing the staging application SQL connection string.')
param stagingSqlSecretUri string = ''

// Variables
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var uniqueSuffix = uniqueString(resourceGroup().id)
var logAnalyticsName = '${resourcePrefix}-law-${uniqueSuffix}'
var appInsightsName = '${resourcePrefix}-ai-${uniqueSuffix}'
var keyVaultName = '${resourcePrefix}-kv-${uniqueSuffix}'
var sqlServerName = '${resourcePrefix}-sql-${uniqueSuffix}'
var appServicePlanName = '${resourcePrefix}-asp-${uniqueSuffix}'
var appServiceName = '${resourcePrefix}-app-${uniqueSuffix}'

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: tags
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

// SQL Server
resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: tags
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

// SQL Firewall Rule - Allow Azure Services
resource sqlFirewallRule 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// SQL Database
resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: databaseName
  location: location
  tags: tags
  sku: {
    name: databaseSku
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: databaseMaxSizeGB * 1024 * 1024 * 1024
    zoneRedundant: databaseZoneRedundant
  }
}

// App Service Plan
resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  tags: tags
  sku: {
    name: appServiceSku
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

// App Service
// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module appServiceAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, appServiceName, 'appService')}'
  params: {
    serverFarmResourceId: appServicePlan.id
    kind: 'app,linux'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: appServiceName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    siteConfig: {
      alwaysOn: appServiceAlwaysOn
      linuxFxVersion: 'DOTNETCORE|${dotnetVersion}'
      healthCheckPath: healthCheckPath
      connectionStrings: empty(productionSqlSecretUri)
        ? null
        : [
            {
              name: 'DefaultConnection'
              type: 'SQLAzure'
              connectionString: '@Microsoft.KeyVault(SecretUri=${productionSqlSecretUri})'
            }
          ]
      appSettings: [
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: appInsights.properties.InstrumentationKey
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsights.properties.ConnectionString
        }
        {
          name: 'ApplicationInsightsAgent_EXTENSION_VERSION'
          value: '~3'
        }
        {
          name: 'ASPNETCORE_ENVIRONMENT'
          value: environment
        }
      ]
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource appService 'Microsoft.Web/sites@2023-01-01' existing = {
  name: appServiceName
}

// Grant App Service access to Key Vault
resource keyVaultAccessPolicy 'Microsoft.KeyVault/vaults/accessPolicies@2023-02-01' = {
  parent: keyVault
  name: 'add'
  properties: {
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: appService.identity.principalId
        permissions: {
          secrets: [
            'get'
            'list'
          ]
        }
      }
    ]
  }
  dependsOn: [
    appServiceAvm
  ]
}

// Store SQL connection string in Key Vault
resource sqlConnectionStringSecret 'Microsoft.KeyVault/vaults/secrets@2023-02-01' = {
  parent: keyVault
  name: 'SqlConnectionString'
  properties: {
    value: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${databaseName};Persist Security Info=False;User ID=${sqlAdminUsername};Password=${sqlAdminPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
  }
}

// App Service Deployment Slot (Staging)
resource appServiceStagingSlot 'Microsoft.Web/sites/slots@2023-01-01' = if (enableStagingSlot) {
  parent: appService
  name: 'staging'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    siteConfig: {
      alwaysOn: appServiceAlwaysOn
      linuxFxVersion: 'DOTNETCORE|${dotnetVersion}'
      connectionStrings: empty(stagingSqlSecretUri)
        ? null
        : [
            {
              name: 'DefaultConnection'
              type: 'SQLAzure'
              connectionString: '@Microsoft.KeyVault(SecretUri=${stagingSqlSecretUri})'
            }
          ]
      appSettings: [
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: appInsights.properties.InstrumentationKey
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsights.properties.ConnectionString
        }
        {
          name: 'ApplicationInsightsAgent_EXTENSION_VERSION'
          value: '~3'
        }
        {
          name: 'ASPNETCORE_ENVIRONMENT'
          value: 'Staging'
        }
      ]
    }
  }
  dependsOn: [
    appServiceAvm
  ]
}

resource stickySqlConnection 'Microsoft.Web/sites/config@2023-01-01' = if (!empty(productionSqlSecretUri) || (enableStagingSlot && !empty(stagingSqlSecretUri))) {
  parent: appService
  name: 'slotConfigNames'
  properties: {
    connectionStringNames: [
      'DefaultConnection'
    ]
  }
  dependsOn: [
    appServiceAvm
  ]
}

// Outputs
output resourceGroupName string = resourceGroup().name
output appServiceName string = appService.name
output appServiceUrl string = 'https://${appService.properties.defaultHostName}'
output appServicePrincipalId string = appService.identity.principalId
output sqlServerName string = sqlServer.name
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output databaseName string = sqlDatabase.name
output keyVaultName string = keyVault.name
output keyVaultUri string = keyVault.properties.vaultUri
output applicationInsightsName string = appInsights.name
output applicationInsightsInstrumentationKey string = appInsights.properties.InstrumentationKey
output applicationInsightsConnectionString string = appInsights.properties.ConnectionString
output stagingSlotUrl string = enableStagingSlot ? 'https://${appServiceStagingSlot!.properties.defaultHostName}' : ''
output stagingSlotPrincipalId string = enableStagingSlot ? appServiceStagingSlot!.identity.principalId : ''
