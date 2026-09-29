// Azure OpenAI Batch API
// Pattern #143 — ai-ml/openai-batch

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'oaibatch'

@description('Owner tag.')
param owner string = 'ai-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

var openaiName = 'oai-${workload}-${environment}'
var storageName = toLower(take(replace('stoaibatch${workload}${environment}', '-', ''), 24))
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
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

resource openai 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: openaiName
  location: location
  tags: tags
  kind: 'OpenAI'
  sku: {
    name: 'S0'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
  }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${openaiName}'
  scope: openai
  properties: {
    workspaceId: logWorkspace.id
    logs: [
      {
        category: 'Audit'
        enabled: true
      }
      {
        category: 'RequestResponse'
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

output openaiEndpoint string = openai.properties.endpoint
output openaiId string = openai.id
