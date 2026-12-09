@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'ai-team@example.com'
@description('Cost center')
param costCenter string = 'CC-AI-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'docintell'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module docIntelligenceAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'docIntelligence-${uniqueString(deployment().name)}'
  params: {
    name: 'cog-docintell-${environment}'
    location: location
    tags: tags
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'FormRecognizer'
    publicNetworkAccess: 'Enabled'
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource docIntelligence 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: 'cog-docintell-${environment}'
}

output cognitiveAccountId string = docIntelligenceAvm.outputs.resourceId
output endpoint string = docIntelligenceAvm.outputs.endpoint
output principalId string = docIntelligence.identity.principalId
