@description('Primary Azure region')
param primaryLocation string = 'eastus'
@description('Secondary Azure region')
param secondaryLocation string = 'westus2'
param environment string = 'dev'
param workload string = 'netapp-crr'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

module anfPrimaryAvm 'br/public:avm/res/net-app/net-app-account:0.12.5' = {
  name: 'avm-${uniqueString(deployment().name, 'anf-primary-${environment}', 'anfPrimary')}'
  params: {
    name: 'anf-primary-${environment}'
    location: primaryLocation
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource anfPrimary 'Microsoft.NetApp/netAppAccounts@2023-05-01' existing = {
  name: 'anf-primary-${environment}'
}

resource poolPrimary 'Microsoft.NetApp/netAppAccounts/capacityPools@2023-05-01' = {
  parent: anfPrimary
  name: 'pool-primary-${environment}'
  location: primaryLocation
  tags: tags
  properties: {
    serviceLevel: 'Premium'
    size: 4398046511104
  }
  dependsOn: [
    anfPrimaryAvm
  ]
}

module anfSecondaryAvm 'br/public:avm/res/net-app/net-app-account:0.12.5' = {
  name: 'avm-${uniqueString(deployment().name, 'anf-secondary-${environment}', 'anfSecondary')}'
  params: {
    name: 'anf-secondary-${environment}'
    location: secondaryLocation
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource anfSecondary 'Microsoft.NetApp/netAppAccounts@2023-05-01' existing = {
  name: 'anf-secondary-${environment}'
}

resource poolSecondary 'Microsoft.NetApp/netAppAccounts/capacityPools@2023-05-01' = {
  parent: anfSecondary
  name: 'pool-secondary-${environment}'
  location: secondaryLocation
  tags: tags
  properties: {
    serviceLevel: 'Premium'
    size: 4398046511104
  }
  dependsOn: [
    anfSecondaryAvm
  ]
}
