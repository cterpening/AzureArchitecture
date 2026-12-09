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

var searchName = 'srch-${environment}-${take(uniqueString(resourceGroup().id), 6)}'

var tags = {
  Environment: environment
  Workload: 'aisearch'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module searchAvm 'br/public:avm/res/search/search-service:0.13.1' = {
  name: 'search-${uniqueString(deployment().name)}'
  params: {
    name: searchName
    location: location
    tags: tags
    sku: 'standard'
    managedIdentities: { systemAssigned: true }
    replicaCount: 1
    partitionCount: 1
    hostingMode: 'Default'
    publicNetworkAccess: 'Enabled'
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource search 'Microsoft.Search/searchServices@2023-11-01' existing = {
  name: searchName
}

output searchServiceId string = searchAvm.outputs.resourceId
output searchServiceName string = searchAvm.outputs.name
output searchPrincipalId string = search.identity.principalId
