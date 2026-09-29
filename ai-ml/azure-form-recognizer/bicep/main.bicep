@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'ai-team@example.com'
@description('Cost center')
param costCenter string = 'CC-AI-001'

var tags = {
  Environment: environment
  Workload: 'docintell'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource docIntelligence 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: 'cog-docintell-${environment}'
  location: location
  tags: tags
  kind: 'FormRecognizer'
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

output cognitiveAccountId string = docIntelligence.id
output endpoint string = docIntelligence.properties.endpoint
output principalId string = docIntelligence.identity.principalId
