@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DATA-001'

@description('Globally unique factory name. Keep the deployed name when adopting a factory.')
param factoryName string = 'adf-${environment}'

type privateFinanceTarget = {
  storageName: string
  sqlServerName: string
  sqlAdminName: string
  sqlAdminObjectId: string
  networkCidr: string
}

@description('Dedicated private finance network, Entra SQL server and ADLS account.')
param privateFinance privateFinanceTarget?

var tags = {
  Environment: environment
  Workload: 'adf'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource dataFactory 'Microsoft.DataFactory/factories@2018-06-01' = {
  name: factoryName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: privateFinance != null ? 'Disabled' : 'Enabled'
  }
}

module privateDeployment '../hardened/deployment.json' = if (privateFinance != null) {
  name: 'finance-private-ingestion'
  params: {
    factoryName: dataFactory.name
    principalId: dataFactory.identity.principalId
    location: location
    tags: tags
    config: privateFinance!
  }
}

output dataFactoryId string = dataFactory.id
output dataFactoryPrincipalId string = dataFactory.identity.principalId
