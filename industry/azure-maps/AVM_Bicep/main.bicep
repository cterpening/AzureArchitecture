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

@description('Azure Maps Gen2 SKU.')
@allowed(['G2'])
param mapsSku string = 'G2'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var accountName = 'maps-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

module mapsAccountAvm 'br/public:avm/res/maps/account:0.2.2' = {
  name: 'avm-${uniqueString(deployment().name, accountName, 'mapsAccount')}'
  params: {
    name: accountName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    sku: mapsSku
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource mapsAccount 'Microsoft.Maps/accounts@2023-06-01' existing = {
  name: accountName
}

output mapsAccountName string = mapsAccount.name
output mapsAccountId string = mapsAccount.id
output systemIdentityPrincipalId string = mapsAccount.identity.principalId
