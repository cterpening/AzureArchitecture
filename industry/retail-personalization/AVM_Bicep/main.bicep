@description('Project name (max 14 chars, lowercase alphanumeric).')
@maxLength(14)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('Log Analytics retention in days.')
param logRetentionDays int = 30

@description('Resource owner.')
param owner string

@description('Cost center.')
param costCenter string

@description('Additional tags.')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = take(uniqueString(resourceGroup().id, projectName), 6)
var commonTags = union({
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}, tags)

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

module openAiAccountAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'openAiAccount-${uniqueString(deployment().name)}'
  params: {
    name: 'oai-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'OpenAI'
    customSubDomainName: 'oai-${projectName}-${resourceSuffix}'
    networkAcls: {
      defaultAction: 'Allow'
      ipRules: []
    }
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAiAccount 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: 'oai-${projectName}-${resourceSuffix}'
}

resource gpt4oDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  parent: openAiAccount
  name: 'gpt-4o'
  sku: {
    name: 'Standard'
    capacity: 1
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o'
      version: '2024-11-20'
    }
  }
  dependsOn: [openAiAccountAvm]
}

module searchServiceAvm 'br/public:avm/res/search/search-service:0.13.1' = {
  name: 'searchService-${uniqueString(deployment().name)}'
  params: {
    name: 'srch-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    sku: 'standard'
    managedIdentities: { systemAssigned: true }
    replicaCount: 1
    partitionCount: 1
    disableLocalAuth: false
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource cosmosDbAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = {
  name: 'cosmos-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  kind: 'GlobalDocumentDB'
  identity: {
    type: 'SystemAssigned'
  }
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

resource recommendationsDatabase 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = {
  parent: cosmosDbAccount
  name: 'recommendations'
  properties: {
    resource: {
      id: 'recommendations'
    }
  }
}

resource userPreferencesContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: recommendationsDatabase
  name: 'user-preferences'
  properties: {
    resource: {
      id: 'user-preferences'
      partitionKey: {
        paths: [
          '/userId'
        ]
        kind: 'Hash'
      }
    }
    options: {
      throughput: 400
    }
  }
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-cosmos'
  scope: cosmosDbAccount
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'DataPlaneRequests'
        enabled: true
      }
      {
        category: 'QueryRuntimeStatistics'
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
output openAiEndpoint string = openAiAccountAvm.outputs.endpoint
output searchServiceName string = searchServiceAvm.outputs.name
output cosmosDbEndpoint string = cosmosDbAccount.properties.documentEndpoint
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
