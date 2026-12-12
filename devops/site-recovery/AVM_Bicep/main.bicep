targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
type RegionalRecovery = {
  dnsLabel: string
  primaryHost: string
  secondaryHost: string
  @minLength(1)
  dataItems: string[]
  @minLength(1)
  businessItems: string[]
  @minLength(1)
  webItems: string[]
}
param multitierRecovery RegionalRecovery?

@description('Primary Azure region')
param locationPrimary string = 'eastus2'

@description('Secondary (recovery) Azure region')
param locationSecondary string = 'westus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'site-recovery'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center code')
param costCenter string = 'CC-DR-001'

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var prefix = 'asr-${environment}'

// ---------------------------------------------------------------------------
// Secondary Resource Group (current scope) hosts ASR vault
// Primary resources in separate RG
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Recovery Services Vault
// ---------------------------------------------------------------------------
module recoveryVaultAvm 'br/public:avm/res/recovery-services/vault:0.14.0' = {
  name: 'avm-${uniqueString(deployment().name, 'rsv-${prefix}-asr', 'recoveryVault')}'
  params: {
    name: 'rsv-${prefix}-asr'
    location: locationSecondary
    tags: tags
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource recoveryVault 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = {
  name: 'rsv-${prefix}-asr'
}

// ---------------------------------------------------------------------------
// Site Recovery Fabrics
// ---------------------------------------------------------------------------
resource fabricPrimary 'Microsoft.RecoveryServices/vaults/replicationFabrics@2023-04-01' = {
  name: 'fabric-primary'
  parent: recoveryVault
  properties: {
    customDetails: {
      instanceType: 'Azure'
      location: locationPrimary
    }
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

resource fabricSecondary 'Microsoft.RecoveryServices/vaults/replicationFabrics@2023-04-01' = {
  name: 'fabric-secondary'
  parent: recoveryVault
  properties: {
    customDetails: {
      instanceType: 'Azure'
      location: locationSecondary
    }
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// Protection Containers
// ---------------------------------------------------------------------------
resource containerPrimary 'Microsoft.RecoveryServices/vaults/replicationFabrics/replicationProtectionContainers@2023-04-01' = {
  name: 'pc-primary'
  parent: fabricPrimary
  properties: {
    providerSpecificInput: []
  }
}

resource containerSecondary 'Microsoft.RecoveryServices/vaults/replicationFabrics/replicationProtectionContainers@2023-04-01' = {
  name: 'pc-secondary'
  parent: fabricSecondary
  properties: {
    providerSpecificInput: []
  }
}

// ---------------------------------------------------------------------------
// Replication Policy
// ---------------------------------------------------------------------------
resource replicationPolicy 'Microsoft.RecoveryServices/vaults/replicationPolicies@2023-04-01' = {
  name: 'policy-24h-rpo'
  parent: recoveryVault
  properties: {
    providerSpecificInput: {
      instanceType: 'A2A'
      multiVmSyncStatus: 'Enable'
    }
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// Protection Container Mapping
// ---------------------------------------------------------------------------
resource containerMapping 'Microsoft.RecoveryServices/vaults/replicationFabrics/replicationProtectionContainers/replicationProtectionContainerMappings@2023-04-01' = {
  name: 'mapping-primary-to-secondary'
  parent: containerPrimary
  properties: {
    targetProtectionContainerId: containerSecondary.id
    policyId: replicationPolicy.id
    providerSpecificInput: {
      instanceType: 'A2A'
    }
  }
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${prefix}-dr'
  location: locationSecondary
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

// ---------------------------------------------------------------------------
// Diagnostic Settings on Vault
// ---------------------------------------------------------------------------
resource vaultDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-vault'
  scope: recoveryVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    recoveryVaultAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output recoveryVaultId string = recoveryVault.id
output replicationPolicyId string = replicationPolicy.id
output logAnalyticsId string = logAnalytics.id

module multitier '../bicep/multitier.bicep' = if (multitierRecovery != null) {
  name: 'ordered-app-recovery'
  params: {
    environment: environment
    locationPrimary: locationPrimary
    locationSecondary: locationSecondary
    vaultName: recoveryVault.name
    primaryFabric: fabricPrimary.name
    secondaryFabric: fabricSecondary.name
    primaryContainer: containerPrimary.name
    tags: tags
    dnsLabel: multitierRecovery!.dnsLabel
    primaryHost: multitierRecovery!.primaryHost
    secondaryHost: multitierRecovery!.secondaryHost
    dataItems: multitierRecovery!.dataItems
    businessItems: multitierRecovery!.businessItems
    webItems: multitierRecovery!.webItems
  }
  dependsOn: [containerMapping]
}
