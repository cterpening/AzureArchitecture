@description('Primary location')
param location string = 'eastus2'
@description('DR location')
param drLocation string = 'westus2'
@description('Environment')
param environment string = 'prod'
@description('Workload')
param workload string = 'siterecovery'
@description('Owner')
param owner string = 'dr-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DR-001'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource primaryVault 'Microsoft.RecoveryServices/vaults@2023-04-01' = {
  name: 'rsv-${workload}-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
  }
  identity: {
    type: 'SystemAssigned'
  }
}

resource drVault 'Microsoft.RecoveryServices/vaults@2023-04-01' = {
  name: 'rsv-${workload}-dr-${environment}'
  location: drLocation
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
  }
  identity: {
    type: 'SystemAssigned'
  }
}

output primaryVaultId string = primaryVault.id
output drVaultId string = drVault.id
