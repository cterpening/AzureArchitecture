@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ai-team@example.com'
@description('Cost center')
param costCenter string = 'CC-AI-001'

var tags = {
  Environment: environment
  Workload: 'applied-ai'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource languageService 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: 'lang-${environment}'
  location: location
  tags: tags
  kind: 'TextAnalytics'
  sku: { name: 'S' }
  identity: { type: 'SystemAssigned' }
  properties: {
    customSubDomainName: 'lang-${environment}'
    publicNetworkAccess: 'Enabled'
  }
}

resource visionService 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: 'vision-${environment}'
  location: location
  tags: tags
  kind: 'ComputerVision'
  sku: { name: 'S1' }
  identity: { type: 'SystemAssigned' }
  properties: {
    customSubDomainName: 'vision-${environment}'
    publicNetworkAccess: 'Enabled'
  }
}

output languageEndpoint string = languageService.properties.endpoint
output visionEndpoint string = visionService.properties.endpoint
