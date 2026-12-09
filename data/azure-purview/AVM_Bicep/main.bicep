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

var tags = {
  Environment: environment
  Workload: 'purview'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// Azure chooses the managed Event Hubs and network-access defaults. The module names the managed resource group managed-rg- followed by the account name.
module purviewAccountAvm 'br/public:avm/res/purview/account:0.10.0' = {
  name: 'avm-${uniqueString(deployment().name, 'purview-${environment}', 'purviewAccount')}'
  params: {
    managedEventHubState: 'NotSpecified'
    name: 'purview-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource purviewAccount 'Microsoft.Purview/accounts@2021-07-01' existing = {
  name: 'purview-${environment}'
}

output purviewAccountId string = purviewAccount.id
output purviewPrincipalId string = purviewAccount.identity.principalId
