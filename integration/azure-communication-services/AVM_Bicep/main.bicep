@description('Location')
param location string = 'eastus'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'comms-team@example.com'
@description('Cost center')
param costCenter string = 'CC-COMMS-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'acs'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module communicationServiceAvm 'br/public:avm/res/communication/communication-service:0.6.0' = {
  name: 'avm-${uniqueString(deployment().name, 'acs-${environment}', 'communicationService')}'
  params: {
    name: 'acs-${environment}'
    location: 'global'
    tags: tags
    dataLocation: 'United States'
    enableTelemetry: enableAvmTelemetry
  }
}

resource communicationService 'Microsoft.Communication/communicationServices@2023-03-31' existing = {
  name: 'acs-${environment}'
}

output communicationServiceId string = communicationService.id
