@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'defender-containers'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Confidential'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var logName = 'log-${workload}-${environment}'
var aksName = 'aks-${workload}-${environment}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksClusterAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, aksName, 'aksCluster')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        availabilityZones: []
        name: 'system'
        count: 2
        vmSize: 'Standard_D2s_v3'
        osType: 'Linux'
        mode: 'System'
      }
    ]
    skuTier: 'Free'
    disableLocalAccounts: false
    publicNetworkAccess: 'Enabled'
    enableStorageProfileDiskCSIDriver: true
    enableStorageProfileFileCSIDriver: true
    enableStorageProfileSnapshotController: true
    omsAgentEnabled: true
    omsAgentUseAADAuth: false
    azurePolicyEnabled: false
    autoUpgradeProfile: { upgradeChannel: 'none' }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${aksName}_${location}'
    monitoringWorkspaceResourceId: logAnalytics.id
    name: aksName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    dnsPrefix: 'aks-${workload}'
    enableTelemetry: enableAvmTelemetry
  }
}
