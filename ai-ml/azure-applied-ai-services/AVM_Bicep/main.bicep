@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'ai-team@example.com'
@description('Cost center')
param costCenter string = 'CC-AI-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'applied-ai'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module languageServiceAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'languageService-${uniqueString(deployment().name)}'
  params: {
    name: 'lang-${environment}'
    location: location
    tags: tags
    sku: 'S'
    managedIdentities: { systemAssigned: true }
    kind: 'TextAnalytics'
    customSubDomainName: 'lang-${environment}'
    publicNetworkAccess: 'Enabled'
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

module visionServiceAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'visionService-${uniqueString(deployment().name)}'
  params: {
    name: 'vision-${environment}'
    location: location
    tags: tags
    sku: 'S1'
    managedIdentities: { systemAssigned: true }
    kind: 'ComputerVision'
    customSubDomainName: 'vision-${environment}'
    publicNetworkAccess: 'Enabled'
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

output languageEndpoint string = languageServiceAvm.outputs.endpoint
output visionEndpoint string = visionServiceAvm.outputs.endpoint
