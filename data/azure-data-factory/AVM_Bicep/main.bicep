@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DATA-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

module dataFactoryAvm 'br/public:avm/res/data-factory/factory:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, factoryName, 'dataFactory')}'
  params: {
    name: factoryName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    publicNetworkAccess: privateFinance != null ? 'Disabled' : 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource dataFactory 'Microsoft.DataFactory/factories@2018-06-01' existing = {
  name: factoryName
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
  dependsOn: [dataFactoryAvm]
}

output dataFactoryId string = dataFactory.id
output dataFactoryPrincipalId string = dataFactory.identity.principalId
