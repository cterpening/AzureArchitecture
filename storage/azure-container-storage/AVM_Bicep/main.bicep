@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'container-storage'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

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

var aksName = 'aks-${workload}-${environment}'

// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksClusterAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, aksName, 'aksCluster')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        availabilityZones: []
        name: 'system'
        count: 3
        vmSize: 'Standard_L8s_v3'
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
    omsAgentEnabled: false
    omsAgentUseAADAuth: false
    azurePolicyEnabled: false
    autoUpgradeProfile: { upgradeChannel: 'none' }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${aksName}_${location}'
    name: aksName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    dnsPrefix: aksName
    enableTelemetry: enableAvmTelemetry
  }
}

module containerStorageExtension 'br/public:avm/res/kubernetes-configuration/extension:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, aksName, 'azurecontainerstorage')}'
  params: {
    clusterName: aksClusterAvm.outputs.name
    clusterType: 'managedCluster'
    name: 'azurecontainerstorage'
    extensionType: 'microsoft.azurecontainerstorage'
    releaseTrain: 'stable'
    configurationSettings: {
      'global.cli.activeControl': 'true'
    }
    enableTelemetry: enableAvmTelemetry
  }
}
