@description('Azure region.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name.')
param workload string = 'maps'

@description('Owner tag.')
param owner string = 'app-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Azure Maps SKU (S0 or G2).')
@allowed(['S0', 'G2'])
param mapsSku string = 'G2'

var accountName = 'maps-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource mapsAccount 'Microsoft.Maps/accounts@2023-06-01' = {
  name: accountName
  location: location
  tags: tags
  sku: {
    name: mapsSku
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    disableLocalAuth: false
  }
}

output mapsAccountName string = mapsAccount.name
output mapsAccountId string = mapsAccount.id
output systemIdentityPrincipalId string = mapsAccount.identity.principalId
