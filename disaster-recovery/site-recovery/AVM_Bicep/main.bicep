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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module primaryVaultAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, 'rsv-${workload}-${environment}', 'primaryVault')}'
  params: {
    name: 'rsv-${workload}-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource primaryVault 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = {
  name: 'rsv-${workload}-${environment}'
}

module drVaultAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, 'rsv-${workload}-dr-${environment}', 'drVault')}'
  params: {
    name: 'rsv-${workload}-dr-${environment}'
    location: drLocation
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource drVault 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = {
  name: 'rsv-${workload}-dr-${environment}'
}

output primaryVaultId string = primaryVault.id
output drVaultId string = drVault.id
