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

var accountName = 'cog-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource cogAccount 'Microsoft.CognitiveServices/accounts@2023-05-01' = {
  name: accountName
  location: location
  tags: tags
  kind: 'CognitiveServices'
  sku: {
    name: sku
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
    customSubDomainName: accountName
  }
}

output accountName string = cogAccount.name
output endpoint string = cogAccount.properties.endpoint
output systemIdentityPrincipalId string = cogAccount.identity.principalId
