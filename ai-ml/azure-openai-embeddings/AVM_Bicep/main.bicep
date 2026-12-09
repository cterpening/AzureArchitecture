@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ai-team@example.com'
@description('Cost center')
param costCenter string = 'CC-AI-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'openai-embeddings'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module openAiAccountAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'openAiAccount-${uniqueString(deployment().name)}'
  params: {
    name: 'oai-embed-${environment}'
    location: location
    tags: tags
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'OpenAI'
    customSubDomainName: 'oai-embed-${environment}'
    publicNetworkAccess: 'Enabled'
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAiAccount 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: 'oai-embed-${environment}'
}

// rev B: upgraded from text-embedding-ada-002 v2
resource embeddingDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  parent: openAiAccount
  name: 'text-embedding-3-large'
  sku: {
    name: 'Standard'
    capacity: 10
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'text-embedding-3-large'
      version: '1'
    }
  }
  dependsOn: [openAiAccountAvm]
}

output openAiEndpoint string = openAiAccountAvm.outputs.endpoint
