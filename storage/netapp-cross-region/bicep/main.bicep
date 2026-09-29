@description('Primary Azure region')
param primaryLocation string = 'eastus'
@description('Secondary Azure region')
param secondaryLocation string = 'westus2'
param environment string = 'dev'
param workload string = 'netapp-crr'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

var tags = { Environment: environment, Workload: workload, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }

resource anfPrimary 'Microsoft.NetApp/netAppAccounts@2023-05-01' = {
  name: 'anf-primary-${environment}'
  location: primaryLocation
  tags: tags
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
}

resource anfSecondary 'Microsoft.NetApp/netAppAccounts@2023-05-01' = {
  name: 'anf-secondary-${environment}'
  location: secondaryLocation
  tags: tags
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
}
