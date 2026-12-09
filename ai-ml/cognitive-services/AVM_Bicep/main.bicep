@description('Azure region.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name.')
param workload string = 'cogsvcs'

@description('Owner tag.')
param owner string = 'ai-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Cognitive Services SKU.')
@allowed(['F0', 'S0'])
param sku string = 'S0'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var accountName = 'cog-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

module cogAccountAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'cogAccount-${uniqueString(deployment().name)}'
  params: {
    name: accountName
    location: location
    tags: tags
    sku: sku
    managedIdentities: { systemAssigned: true }
    kind: 'CognitiveServices'
    publicNetworkAccess: 'Enabled'
    customSubDomainName: accountName
    restrictOutboundNetworkAccess: false
    disableLocalAuth: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource cogAccount 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: accountName
}

output accountName string = cogAccountAvm.outputs.name
output endpoint string = cogAccountAvm.outputs.endpoint
output systemIdentityPrincipalId string = cogAccount.identity.principalId
