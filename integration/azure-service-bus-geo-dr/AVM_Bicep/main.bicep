@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'integration-team@example.com'
@description('Cost center')
param costCenter string = 'CC-INT-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'service-bus-geo-dr'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
module sbPrimaryAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, 'sbns-primary-${environment}', 'sbPrimary')}'
  params: {
    name: 'sbns-primary-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    skuObject: {
      name: 'Premium'
      capacity: 1
    }
    disableLocalAuth: false
    authorizationRules: []
    requireInfrastructureEncryption: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource sbPrimary 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: 'sbns-primary-${environment}'
}

module sbSecondaryAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, 'sbns-secondary-${environment}', 'sbSecondary')}'
  params: {
    name: 'sbns-secondary-${environment}'
    location: 'westus2'
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    skuObject: {
      name: 'Premium'
      capacity: 1
    }
    disableLocalAuth: false
    authorizationRules: []
    requireInfrastructureEncryption: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource sbSecondary 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: 'sbns-secondary-${environment}'
}

resource geoReplication 'Microsoft.ServiceBus/namespaces/disasterRecoveryConfigs@2022-10-01-preview' = {
  parent: sbPrimary
  name: 'sbdr-${environment}'
  properties: {
    partnerNamespace: sbSecondary.id
  }
  dependsOn: [
    sbPrimaryAvm
    sbSecondaryAvm
  ]
}

output primaryEndpoint string = sbPrimary.properties.serviceBusEndpoint
