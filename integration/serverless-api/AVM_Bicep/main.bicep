// Serverless API with Azure Functions and API Management
// This Bicep template deploys a serverless API using Azure Functions
// with API Management as the gateway layer.

@description('Lowercase alphanumeric prefix for resource names.')
@minLength(1)
@maxLength(23)
param resourcePrefix string = 'svrlessapi'

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Development'
  Project: 'ServerlessAPI'
  ManagedBy: 'Bicep'
}

@description('Create the monitoring workspace, Application Insights and APIM logger.')
param enableMonitoring bool = true

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Flex Consumption hosting SKU for the Function app.')
@allowed(['FC1'])
param functionAppPlanSku string = 'FC1'

@description('Keep one HTTP instance always ready. This incurs baseline charges.')
param functionAppAlwaysOn bool = false

@description('Isolated .NET version. Publish a package with a matching target framework.')
@allowed(['10.0', '11.0'])
param dotnetVersion string = '11.0'

@description('Environment name')
@allowed([
  'Development'
  'Staging'
  'Production'
])
param environment string = 'Development'

@description('List of allowed CORS origins')
param corsAllowedOrigins array = ['*']

@description('API Management publisher name')
param apimPublisherName string

@description('API Management publisher email')
param apimPublisherEmail string

@description('API Management SKU')
@allowed([
  'Developer_1'
  'Basic_1'
  'Standard_1'
  'Premium_1'
])
param apimSku string = 'Developer_1'

@description('Require subscription key for API access')
param apimSubscriptionRequired bool = true

@description('Configure API routes and retrieve the host key. Set false to publish a new host before exposing it.')
param configureApiBackend bool = true

@description('Number of calls allowed per rate limit period')
@minValue(1)
param apimRateLimitCalls int = 100

@description('Rate limit period in seconds')
@minValue(1)
@maxValue(300)
param apimRateLimitPeriod int = 60

@description('Enable Cosmos DB deployment')
param enableCosmosDb bool = false

@description('Name of the Cosmos DB database')
param cosmosDatabaseName string = 'ApiDatabase'

@description('Name of the Cosmos DB container')
param cosmosContainerName string = 'Items'

@description('Cosmos DB throughput (RU/s)')
@minValue(400)
@maxValue(1000000)
param cosmosThroughput int = 400

// Variables
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var uniqueSuffix = uniqueString(resourceGroup().id)
var logAnalyticsName = '${resourcePrefix}-law-${uniqueSuffix}'
var appInsightsName = '${resourcePrefix}-ai-${uniqueSuffix}'
var storageAccountName = '${take(resourcePrefix, 9)}st${length(resourcePrefix) <= 9 ? uniqueSuffix : uniqueString(resourceGroup().id, resourcePrefix)}'
var keyVaultName = '${take(resourcePrefix, 7)}-kv-${length(resourcePrefix) <= 7 ? uniqueSuffix : uniqueString(resourceGroup().id, resourcePrefix)}'
var appServicePlanName = '${resourcePrefix}-flex-asp-${uniqueSuffix}'
var functionAppName = '${resourcePrefix}-flex-func-${uniqueSuffix}'
var apimName = '${resourcePrefix}-apim-${uniqueSuffix}'
var cosmosAccountName = '${resourcePrefix}-cosmos-${uniqueSuffix}'

// Log Analytics Workspace
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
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
resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// Storage Account for Functions
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storageAccount
  name: 'default'
}

resource deploymentContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'function-releases'
  properties: {
    publicAccess: 'None'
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

// App Service Plan for Functions
resource appServicePlan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: appServicePlanName
  location: location
  tags: tags
  sku: {
    name: functionAppPlanSku
    tier: 'FlexConsumption'
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

// Function App
// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module functionAppAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, functionAppName, 'functionApp')}'
  params: {
    serverFarmResourceId: appServicePlan.id
    kind: 'functionapp,linux'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: functionAppName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    functionAppConfig: {
      runtime: {
        name: 'dotnet-isolated'
        version: dotnetVersion
      }
      deployment: {
        storage: {
          type: 'blobContainer'
          value: '${storageAccount.properties.primaryEndpoints.blob}${deploymentContainer.name}'
          authentication: {
            type: 'SystemAssignedIdentity'
          }
        }
      }
      scaleAndConcurrency: {
        maximumInstanceCount: 100
        instanceMemoryMB: 2048
        alwaysReady: functionAppAlwaysOn ? [{ name: 'http', instanceCount: 1 }] : []
      }
    }
    siteConfig: {
      cors: {
        allowedOrigins: corsAllowedOrigins
      }
      appSettings: concat(
        [
          { name: 'AzureWebJobsStorage__accountName', value: storageAccount.name }
          { name: 'AzureWebJobsStorage__credential', value: 'managedidentity' }
          { name: 'ASPNETCORE_ENVIRONMENT', value: environment }
        ],
        enableMonitoring
          ? [
              { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: appInsights!.properties.ConnectionString }
            ]
          : []
      )
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource functionApp 'Microsoft.Web/sites@2024-04-01' existing = {
  name: functionAppName
}

var blobOwnerRoleId = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
)

resource hostStorageRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: storageAccount
  name: guid(storageAccount.id, functionApp.id, blobOwnerRoleId)
  properties: {
    roleDefinitionId: blobOwnerRoleId
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    functionAppAvm
  ]
}

// Grant Function App access to Key Vault
resource keyVaultAccessPolicy 'Microsoft.KeyVault/vaults/accessPolicies@2023-02-01' = {
  parent: keyVault
  name: 'add'
  properties: {
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: functionApp.identity.principalId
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
    functionAppAvm
  ]
}

// API Management
resource apiManagement 'Microsoft.ApiManagement/service@2023-05-01-preview' = {
  name: apimName
  location: location
  tags: tags
  sku: {
    name: split(apimSku, '_')[0]
    capacity: int(split(apimSku, '_')[1])
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherEmail: apimPublisherEmail
    publisherName: apimPublisherName
  }
}

// API Management Logger
resource apimLogger 'Microsoft.ApiManagement/service/loggers@2023-05-01-preview' = if (enableMonitoring) {
  parent: apiManagement
  name: 'appinsights-logger'
  properties: {
    loggerType: 'applicationInsights'
    resourceId: appInsights.id
    credentials: {
      instrumentationKey: appInsights!.properties.InstrumentationKey
    }
  }
}

// API Management API
resource apimApi 'Microsoft.ApiManagement/service/apis@2023-05-01-preview' = if (configureApiBackend) {
  parent: apiManagement
  name: 'functions-api'
  properties: {
    displayName: 'Functions API'
    path: 'api'
    protocols: ['https']
    serviceUrl: 'https://${functionApp.properties.defaultHostName}/api'
    subscriptionRequired: apimSubscriptionRequired
  }
  dependsOn: [
    functionAppAvm
  ]
}

var operations = [
  { name: 'list-items', method: 'GET', path: '/items' }
  { name: 'get-item', method: 'GET', path: '/items/{id}' }
  { name: 'create-item', method: 'POST', path: '/items' }
  { name: 'update-item', method: 'PUT', path: '/items/{id}' }
  { name: 'delete-item', method: 'DELETE', path: '/items/{id}' }
  { name: 'health', method: 'GET', path: '/health' }
]

resource apiOperations 'Microsoft.ApiManagement/service/apis/operations@2023-05-01-preview' = [
  for operation in operations: if (configureApiBackend) {
    parent: apimApi
    name: operation.name
    properties: {
      displayName: operation.name
      method: operation.method
      urlTemplate: operation.path
      templateParameters: contains(operation.path, '{id}')
        ? [
            { name: 'id', type: 'string', required: true }
          ]
        : []
    }
  }
]

resource functionKey 'Microsoft.ApiManagement/service/namedValues@2023-05-01-preview' = if (configureApiBackend) {
  parent: apiManagement
  name: 'function-key'
  properties: {
    displayName: 'function-key'
    secret: true
    value: listKeys('${functionApp.id}/host/default', '2024-04-01').functionKeys.default
  }
  dependsOn: [
    hostStorageRole

    functionAppAvm
  ]
}

// API Management Backend
resource apimBackend 'Microsoft.ApiManagement/service/backends@2023-05-01-preview' = if (configureApiBackend) {
  parent: apiManagement
  name: 'functions-backend'
  properties: {
    protocol: 'http'
    url: 'https://${functionApp.properties.defaultHostName}/api'
    credentials: {
      header: {
        'x-functions-key': ['{{${functionKey.name}}}']
      }
    }
  }
  dependsOn: [
    functionAppAvm
  ]
}

var originElements = join(
  map(
    corsAllowedOrigins,
    origin => '<origin>${replace(replace(replace(origin, '&', '&amp;'), '<', '&lt;'), '>', '&gt;')}</origin>'
  ),
  ''
)

var corsPolicy = empty(corsAllowedOrigins) ? '' : format(loadTextContent('../bicep/api-cors.xml'), originElements)

// API Management Policy
resource apimApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2023-05-01-preview' = if (configureApiBackend) {
  parent: apimApi
  name: 'policy'
  properties: {
    value: format(
      loadTextContent('../bicep/api-policy.xml'),
      apimBackend.name,
      apimRateLimitCalls,
      apimRateLimitPeriod,
      corsPolicy
    )
    format: 'xml'
  }
}

// Cosmos DB (Optional)
resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = if (enableCosmosDb) {
  name: cosmosAccountName
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
  }
}

resource cosmosDatabase 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = if (enableCosmosDb) {
  parent: cosmosAccount
  name: cosmosDatabaseName
  properties: {
    resource: {
      id: cosmosDatabaseName
    }
    options: {
      throughput: cosmosThroughput
    }
  }
}

resource cosmosContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = if (enableCosmosDb) {
  parent: cosmosDatabase
  name: cosmosContainerName
  properties: {
    resource: {
      id: cosmosContainerName
      partitionKey: {
        paths: ['/id']
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [
          {
            path: '/*'
          }
        ]
      }
    }
  }
}

@description('Optional browser session API using an Entra web app and a dedicated RBAC Key Vault. See bff/README.md for its properties.')
param spaBff object = {}

module browserApi '../bicep/spa-bff.bicep' = if (!empty(spaBff)) {
  name: 'spa-bff'
  params: { gatewayName: apiManagement.name, gatewayPrincipal: apiManagement.identity.principalId, config: spaBff }
}

output resourceGroupName string = resourceGroup().name
output functionAppName string = functionApp.name
output functionAppUrl string = 'https://${functionApp.properties.defaultHostName}'
output functionAppPrincipalId string = functionApp.identity.principalId
output apiManagementName string = apiManagement.name
output apiManagementGatewayUrl string = apiManagement.properties.gatewayUrl
output apiManagementPortalUrl string = apiManagement.properties.developerPortalUrl
output keyVaultName string = keyVault.name
output keyVaultUri string = keyVault.properties.vaultUri
output storageAccountName string = storageAccount.name
output applicationInsightsName string = enableMonitoring ? appInsights.name : ''
output applicationInsightsInstrumentationKey string = enableMonitoring ? appInsights!.properties.InstrumentationKey : ''
output applicationInsightsConnectionString string = enableMonitoring ? appInsights!.properties.ConnectionString : ''
output cosmosDbEndpoint string = enableCosmosDb ? cosmosAccount!.properties.documentEndpoint : ''
output apiBaseUrl string = '${apiManagement.properties.gatewayUrl}/api'
