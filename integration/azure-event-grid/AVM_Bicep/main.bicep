@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'platform-team@example.com'
@description('Cost center')
param costCenter string = 'CC-INT-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var storageAccountName = 'stevtgrid${environment}${take(uniqueString(resourceGroup().id), 6)}'

var tags = {
  Environment: environment
  Workload: 'eventgrid'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.
module eventGridTopicAvm 'br/public:avm/res/event-grid/topic:0.10.0' = {
  name: 'avm-${uniqueString(deployment().name, 'egt-${environment}', 'eventGridTopic')}'
  params: {
    name: 'egt-${environment}'
    location: location
    tags: tags
    disableLocalAuth: false
    minimumTlsVersionAllowed: '1.2'
    inputSchema: 'EventGridSchema'
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventGridTopic 'Microsoft.EventGrid/topics@2023-12-15-preview' existing = {
  name: 'egt-${environment}'
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
  }
}

output eventGridTopicId string = eventGridTopic.id
output eventGridTopicEndpoint string = eventGridTopic.properties.endpoint
output storageAccountId string = storage.id
