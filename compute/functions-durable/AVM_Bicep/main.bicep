@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'durfn'

@description('Owner tag value.')
param owner string = 'app-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Immutable trained classifier ID. Null preserves the original Functions host.')
@minLength(2)
@maxLength(64)
param documentClassifierId string?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var className = 'docs-${workload}-${environment}'
var classifierId = documentClassifierId ?? ''
var lettersAndDigits = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
var invalidClassifierChars = filter(
  range(0, length(classifierId)),
  i => !contains('${lettersAndDigits}._~-', substring(classifierId, i, 1))
)
var validClassifierId = contains(lettersAndDigits, first(classifierId)) && empty(invalidClassifierChars)
var classificationSettings = documentClassifierId != null
  ? [
      { name: 'CLASSIFIER_ID', value: validClassifierId ? classifierId : fail('Invalid trained classifier ID.') }
      { name: 'CLASSIFIER_ENDPOINT', value: 'https://${className}.cognitiveservices.azure.com/' }
      { name: 'DOCUMENT_BLOB_ENDPOINT', value: storageAccount.properties.primaryEndpoints.blob }
      { name: 'MANIFEST_ENDPOINT', value: 'https://${className}.documents.azure.com:443/' }
      { name: 'ClassifyBus__fullyQualifiedNamespace', value: '${className}.servicebus.windows.net' }
    ]
  : []

var storageAccountName = take(toLower(replace('st${workload}${environment}', '-', '')), 24)
var appInsightsName = 'appi-${workload}-${environment}'
var funcPlanName = 'plan-${workload}-${environment}'
var funcAppName = 'func-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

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
  }
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspace.id
  }
}

resource funcPlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: funcPlanName
  location: location
  tags: tags
  kind: 'functionapp'
  sku: {
    name: 'Y1'
    tier: 'Dynamic'
  }
  properties: {
    reserved: true
  }
}

// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module funcAppAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, funcAppName, 'funcApp')}'
  params: {
    serverFarmResourceId: funcPlan.id
    kind: 'functionapp,linux'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: funcAppName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'Python|3.11'
      appSettings: concat(
        [
          {
            name: 'AzureWebJobsStorage'
            value: 'DefaultEndpointsProtocol=https;AccountName=${storageAccount.name};EndpointSuffix=${az.environment().suffixes.storage};AccountKey=${storageAccount.listKeys().keys[0].value}'
          }
          {
            name: 'FUNCTIONS_EXTENSION_VERSION'
            value: '~4'
          }
          {
            name: 'FUNCTIONS_WORKER_RUNTIME'
            value: 'python'
          }
          {
            name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
            value: appInsights.properties.InstrumentationKey
          }
          {
            name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
            value: appInsights.properties.ConnectionString
          }
          {
            name: 'DURABLE_TASK_HUB_NAME'
            value: 'DurableFanOutHub'
          }
        ],
        classificationSettings
      )
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource funcApp 'Microsoft.Web/sites@2023-01-01' existing = {
  name: funcAppName
}

module classification '../bicep/classification.bicep' = if (documentClassifierId != null) {
  name: 'document-classification'
  params: {
    name: className
    location: location
    tags: tags
    storageName: storageAccount.name
    principalId: funcApp.identity.principalId
  }
  dependsOn: [
    funcAppAvm
  ]
}

output functionAppName string = funcApp.name
output functionAppHostname string = funcApp.properties.defaultHostName
output appInsightsConnectionString string = appInsights.properties.ConnectionString
output storageAccountName string = storageAccount.name
output systemIdentityPrincipalId string = funcApp.identity.principalId
