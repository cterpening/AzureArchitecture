// Azure Functions Flex Consumption Plan
// Pattern #152 — compute/functions-flex-consumption

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'flexfunc'

@description('Owner tag.')
param owner string = 'platform-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Supported .NET isolated worker version for the Flex host.')
param dotnetVersion string = '11.0'

@description('Create Application Insights, Log Analytics and diagnostic settings.')
param enableMonitoring bool = true

@description('Globally unique ADLS account name for the Software Carbon Intensity example. Empty keeps the host-only configuration.')
param sciStorageAccountName string = ''

@description('Existing same-group Foundry account and custom subdomain. Enables the Python content worker in Azure public cloud.')
param contentFoundryAccount string = ''

@description('Optional same-account Azure OpenAI chat deployment for PDF and WAV service intake.')
param contentMappingDeployment string = ''

var contentSettings = empty(contentFoundryAccount) ? (empty(contentMappingDeployment) ? [] : fail('Supply the Foundry account when enabling mapping.')) : concat([
  { name: 'CONTENT_FOUNDRY_URL', value: 'https://${contentFoundryAccount}.cognitiveservices.azure.com' }
  { name: 'CONTENT_BLOB_URL', value: storage.properties.primaryEndpoints.blob }
  { name: 'CONTENT_TOPIC', value: storage.id }
  { name: 'CONTENT_COSMOS_URL', value: 'https://${storageName}-cu.documents.azure.com:443/' }
], empty(contentMappingDeployment) ? [] : [
  { name: 'CONTENT_MAPPING_DEPLOYMENT', value: contentMappingDeployment }
  { name: 'CONTENT_OPENAI_URL', value: 'https://${contentFoundryAccount}.openai.azure.com' }
])

@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var planName = 'asp-flex-${workload}-${environment}'
var funcName = 'func-${workload}-${environment}'
var storageName = toLower(take(replace('stflex${workload}${environment}', '-', ''), 24))
var workspaceName = 'log-${workload}-${environment}'
var appiName = 'appi-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: appiName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logWorkspace!.id
  }
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

resource plan 'Microsoft.Web/serverfarms@2022-09-01' = {
  name: planName
  location: location
  tags: tags
  sku: {
    name: 'FC1'
    tier: 'FlexConsumption'
  }
  kind: 'functionapp'
  properties: {
    reserved: true
  }
}

resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = {
  parent: storage
  name: 'default'
}

resource releases 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobs
  name: 'function-releases'
  properties: {
    publicAccess: 'None'
  }
}

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module funcAppAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, funcName, 'funcApp')}'
  params: {
    serverFarmResourceId: plan.id
    kind: 'functionapp,linux'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: funcName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    functionAppConfig: {
      runtime: {
        name: empty(contentFoundryAccount) ? 'dotnet-isolated' : 'python'
        version: empty(contentFoundryAccount) ? dotnetVersion : '3.12'
      }
      deployment: {
        storage: {
          type: 'blobContainer'
          value: '${storage.properties.primaryEndpoints.blob}${releases.name}'
          authentication: {
            type: 'SystemAssignedIdentity'
          }
        }
      }
      scaleAndConcurrency: {
        maximumInstanceCount: 100
        instanceMemoryMB: 2048
      }
    }
    siteConfig: {
      appSettings: concat(
        [
          { name: 'AzureWebJobsStorage__accountName', value: storage.name }
        ],
        contentSettings,
        !empty(sciStorageAccountName)
          ? [
              {
                name: 'SCI_STORAGE_BLOB_ENDPOINT'
                value: 'https://${sciStorageAccountName}.blob.${az.environment().suffixes.storage}'
              }
            ]
          : [],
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

resource funcApp 'Microsoft.Web/sites@2024-04-01' existing = {
  name: funcName
}

var blobOwnerRole = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
)

resource storageGrant 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storage.id, funcApp.id, blobOwnerRole)
  scope: storage
  properties: {
    roleDefinitionId: blobOwnerRole
    principalId: funcApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    funcAppAvm
  ]
}

resource funcDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'diag-functions-flex-consumption'
  scope: funcApp
  properties: {
    workspaceId: logWorkspace!.id
    logs: [{ categoryGroup: 'allLogs', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
  dependsOn: [
    funcAppAvm
  ]
}

output functionAppHostname string = funcApp.properties.defaultHostName

module contentPipeline '../examples/content-processing/deployment.json' = if (!empty(contentFoundryAccount)) {
  name: 'content-processing'
  params: {
    location: location
    storageName: storage.name
    foundryName: empty(sciStorageAccountName) ? contentFoundryAccount : fail('Use separate hosts for the Python content worker and the .NET carbon app.')
    enableMapping: !empty(contentMappingDeployment)
    workerPrincipalId: funcApp.identity.principalId
    tags: tags
  }
  dependsOn: [funcAppAvm]
}

module sciStorage '../bicep/./sci-storage.bicep' = if (!empty(sciStorageAccountName)) {
  name: 'sci-storage'
  params: {
    accountName: sciStorageAccountName
    location: location
    tags: tags
    principalId: funcApp.identity.principalId
    functionId: funcApp.id
  }
  dependsOn: [
    funcAppAvm
  ]
}
