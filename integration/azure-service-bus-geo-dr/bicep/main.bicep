@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'integration-team@example.com'
@description('Cost center')
param costCenter string = 'CC-INT-002'

var tags = {
  Environment: environment
  Workload: 'service-bus-geo-dr'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource sbPrimary 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: 'sbns-primary-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Premium'
    capacity: 1
  }
  identity: { type: 'SystemAssigned' }
}

resource sbSecondary 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: 'sbns-secondary-${environment}'
  location: 'westus2'
  tags: tags
  sku: {
    name: 'Premium'
    capacity: 1
  }
  identity: { type: 'SystemAssigned' }
}

resource geoReplication 'Microsoft.ServiceBus/namespaces/disasterRecoveryConfigs@2022-10-01-preview' = {
  parent: sbPrimary
  name: 'sbdr-${environment}'
  properties: {
    partnerNamespace: sbSecondary.id
  }
}

output primaryEndpoint string = sbPrimary.properties.serviceBusEndpoint
