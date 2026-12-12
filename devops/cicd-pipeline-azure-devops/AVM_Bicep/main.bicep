// CI/CD Pipeline with Azure DevOps - Bicep Implementation
// Source: https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/devops-dotnet-baseline

@description('Name of the project, used as a prefix for resource names')
@minLength(3)
@maxLength(10)
param projectName string

@description('Environment name (dev, staging, prod)')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string = 'dev'

@description('Azure region for resource deployment')
param location string = resourceGroup().location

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

@description('SQL Database SKU name')
@allowed([
  'Basic'
  'S0'
  'S1'
  'S2'
  'P1'
  'P2'
])
param sqlDatabaseSku string = 'Basic'

@description('Administrator username for SQL Server')
param sqlAdminUsername string = 'sqladmin'

@description('Administrator password for SQL Server')
@secure()
param sqlAdminPassword string

@description('Enable Application Insights and Log Analytics')
param enableMonitoring bool = true

@description('Enable Azure Key Vault for secrets management')
param enableKeyVault bool = true

type dscCertificateReader = {
  principalId: string
  secretName: string
}

@description('Federated Azure DevOps service connection principal and its existing tenant certificate secret.')
param m365CertificateReader dscCertificateReader?

module m365Certificate '../bicep/m365-dsc.bicep' = if (m365CertificateReader != null) {
  name: 'm365-cert-${uniqueString(resourceGroup().id)}'
  params: {
    vaultName: enableKeyVault ? keyVault!.name : fail('The tenant configuration pipeline needs its environment Key Vault.')
    readerId: m365CertificateReader!.principalId
    secretName: m365CertificateReader!.secretName
  }
  dependsOn: [ keyVault ]
}

@description('Enable deployment slots for blue-green deployments')
param enableDeploymentSlots bool = true

@description('Name of the deployment slot')
param deploymentSlotName string = 'staging'

@description('Log retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Cost center for resource tagging')
param costCenter string = 'Engineering'

@description('Additional tags to apply to all resources')
param tags object = {}

// Variables
type apiopsGrant = {
  serviceName: string
  principalId: string
  mode: 'extract' | 'publish'
}

@description('Optional federated pipeline principal and existing APIM service in this resource group.')
param apiopsAccess apiopsGrant?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

module apiopsRoles '../bicep/./apiops-access.bicep' = if (apiopsAccess != null) {
  name: 'apiops-service-access'
  params: {
    serviceName: apiopsAccess!.serviceName
    principalId: apiopsAccess!.principalId
    mode: apiopsAccess!.mode
  }
}

var namePrefix = '${projectName}-${environment}'
var uniqueSuffix = uniqueString(resourceGroup().id)
var appServicePlanName = '${namePrefix}-asp'
var appServiceName = '${namePrefix}-app-${uniqueSuffix}'
var sqlServerName = '${namePrefix}-sql-${uniqueSuffix}'
var sqlDatabaseName = '${projectName}db'
var keyVaultName = '${namePrefix}-kv-${uniqueSuffix}'
var storageAccountName = replace('${namePrefix}st${uniqueSuffix}', '-', '')
var appInsightsName = '${namePrefix}-ai'
var logAnalyticsName = '${namePrefix}-law'

var commonTags = union(tags, {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  Architecture: 'CI/CD Pipeline'
  CostCenter: costCenter
  DeployedBy: 'Azure DevOps'
})

// Storage Account
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: take(storageAccountName, 24)
  location: location
  sku: {
    name: environment == 'prod' ? 'Standard_GRS' : 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
  tags: commonTags
}

resource artifactsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/artifacts'
  properties: {
    publicAccess: 'None'
  }
}

resource logsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/logs'
  properties: {
    publicAccess: 'None'
  }
}

resource backupsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/backups'
  properties: {
    publicAccess: 'None'
  }
}

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: logAnalyticsName
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
  tags: commonTags
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: appInsightsName
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: enableMonitoring ? logAnalytics.id : null
  }
  tags: commonTags
}

// App Service Plan
resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  sku: {
    name: appServiceSku
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
  tags: commonTags
}

// App Service
// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module appServiceAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, appServiceName, 'appService')}'
  params: {
    serverFarmResourceId: appServicePlan.id
    kind: 'app'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: appServiceName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|10.0'
      alwaysOn: environment == 'prod'
      minTlsVersion: '1.2'
      ftpsState: 'FtpsOnly'
      healthCheckPath: '/health'
      appSettings: concat(
        [
          {
            name: 'ASPNETCORE_ENVIRONMENT'
            value: environment == 'prod'
              ? 'Production'
              : '${toUpper(substring(environment, 0, 1))}${substring(environment, 1)}'
          }
          {
            name: 'WEBSITE_RUN_FROM_PACKAGE'
            value: '1'
          }
        ],
        enableMonitoring
          ? [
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
            ]
          : [],
        enableKeyVault
          ? [
              {
                name: 'KeyVaultName'
                value: keyVault.name
              }
            ]
          : []
      )
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource appService 'Microsoft.Web/sites@2023-01-01' existing = {
  name: appServiceName
}

// Deployment Slot
resource deploymentSlot 'Microsoft.Web/sites/slots@2023-01-01' = if (enableDeploymentSlots) {
  parent: appService
  name: deploymentSlotName
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|10.0'
      alwaysOn: false
      minTlsVersion: '1.2'
      ftpsState: 'FtpsOnly'
      healthCheckPath: '/health'
      appSettings: concat(
        [
          {
            name: 'ASPNETCORE_ENVIRONMENT'
            value: 'Staging'
          }
          {
            name: 'WEBSITE_RUN_FROM_PACKAGE'
            value: '1'
          }
        ],
        enableMonitoring
          ? [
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
            ]
          : [],
        enableKeyVault
          ? [
              {
                name: 'KeyVaultName'
                value: keyVault.name
              }
            ]
          : []
      )
    }
  }
  tags: commonTags
  dependsOn: [
    appServiceAvm
  ]
}

// SQL Server
resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'Application'
      login: 'AzureAD Admin'
      sid: appService.identity.principalId
      tenantId: subscription().tenantId
      azureADOnlyAuthentication: false
    }
  }
  tags: commonTags
  dependsOn: [
    appServiceAvm
  ]
}

// SQL Database
resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: sqlDatabaseName
  location: location
  sku: {
    name: sqlDatabaseSku
    tier: sqlDatabaseSku
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    zoneRedundant: environment == 'prod'
  }
  tags: commonTags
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

// Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = if (enableKeyVault) {
  name: take(keyVaultName, 24)
  location: location
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: environment == 'prod'
    networkAcls: {
      bypass: 'AzureServices'
      defaultAction: 'Allow'
    }
  }
  tags: commonTags
}

// Key Vault Secret - SQL Connection String
resource sqlConnectionStringSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = if (enableKeyVault) {
  parent: keyVault
  name: 'SqlConnectionString'
  properties: {
    value: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${sqlDatabase.name};Persist Security Info=False;User ID=${sqlAdminUsername};Password=${sqlAdminPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
  }
}

// Key Vault Secret - Application Insights Key
resource appInsightsKeySecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = if (enableKeyVault && enableMonitoring) {
  parent: keyVault
  name: 'ApplicationInsightsKey'
  properties: {
    value: enableMonitoring ? appInsights!.properties.InstrumentationKey : ''
  }
}

// Key Vault Secret - Storage Connection String
resource storageConnectionStringSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = if (enableKeyVault) {
  parent: keyVault
  name: 'StorageConnectionString'
  properties: {
    value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};AccountKey=${storageAccount.listKeys().keys[0].value};EndpointSuffix=${az.environment().suffixes.storage}'
  }
}

// RBAC - App Service to Key Vault
resource appServiceKvSecretsUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enableKeyVault) {
  name: guid(keyVault.id, appService.id, 'Key Vault Secrets User')
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    ) // Key Vault Secrets User
    principalId: appService.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    appServiceAvm
  ]
}

// RBAC - Deployment Slot to Key Vault
resource slotKvSecretsUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (enableKeyVault && enableDeploymentSlots) {
  name: guid(keyVault.id, deploymentSlot.id, 'Key Vault Secrets User')
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    ) // Key Vault Secrets User
    principalId: enableDeploymentSlots ? deploymentSlot!.identity.principalId : ''
    principalType: 'ServicePrincipal'
  }
}

// RBAC - App Service to Storage
resource appServiceStorageBlobContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, appService.id, 'Storage Blob Data Contributor')
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
    ) // Storage Blob Data Contributor
    principalId: appService.identity.principalId
    principalType: 'ServicePrincipal'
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
output deploymentSlotName string = enableDeploymentSlots ? deploymentSlot.name : ''
output deploymentSlotUrl string = enableDeploymentSlots ? 'https://${deploymentSlot.properties.defaultHostName}' : ''
output sqlServerName string = sqlServer.name
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output sqlDatabaseName string = sqlDatabase.name
output storageAccountName string = storageAccount.name
output keyVaultName string = enableKeyVault ? keyVault.name : ''
output keyVaultUri string = enableKeyVault ? keyVault.properties.vaultUri : ''
output applicationInsightsName string = enableMonitoring ? appInsights.name : ''
output applicationInsightsInstrumentationKey string = enableMonitoring ? appInsights.properties.InstrumentationKey : ''
output logAnalyticsWorkspaceName string = enableMonitoring ? logAnalytics.name : ''
