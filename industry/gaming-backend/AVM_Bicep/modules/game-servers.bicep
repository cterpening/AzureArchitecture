targetScope = 'resourceGroup'

param aksClusterName string
param vnetName string
param vnetAddressSpace string
param aksSubnetPrefix string
param dataSubnetPrefix string
param apimSubnetPrefix string
param location string
param kubernetesVersion string = ''
param systemVmSize string
param gameVmSize string
param gameNodeMinCount int
param gameNodeMaxCount int
param logAnalyticsWorkspaceId string
param tags object

// ---------------------------------------------------------------------------
// NSGs
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

resource aksNsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-aks-${aksClusterName}'
  location: location
  tags: tags
}

resource dataNsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-data-${aksClusterName}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'deny-internet-inbound'
        properties: {
          priority: 100
          protocol: '*'
          access: 'Deny'
          direction: 'Inbound'
          sourceAddressPrefix: 'Internet'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Virtual network
// ---------------------------------------------------------------------------

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-aks'
        properties: {
          addressPrefix: aksSubnetPrefix
          networkSecurityGroup: { id: aksNsg.id }
        }
      }
      {
        name: 'snet-data'
        properties: {
          addressPrefix: dataSubnetPrefix
          networkSecurityGroup: { id: dataNsg.id }
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
      {
        name: 'snet-apim'
        properties: {
          addressPrefix: apimSubnetPrefix
        }
      }
    ]
  }
}

var aksSubnetId = '${vnet.id}/subnets/snet-aks'

// ---------------------------------------------------------------------------
// AKS cluster
// ---------------------------------------------------------------------------

// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, aksClusterName, 'aks')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        availabilityZones: []
        name: 'system'
        count: 2
        vmSize: systemVmSize
        osType: 'Linux'
        mode: 'System'
        vnetSubnetResourceId: aksSubnetId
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
    azurePolicyEnabled: true
    autoUpgradeProfile: { upgradeChannel: 'none' }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${aksClusterName}_${location}'
    networkPlugin: 'azure'
    networkPolicy: 'azure'
    monitoringWorkspaceResourceId: logAnalyticsWorkspaceId
    name: aksClusterName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    kubernetesVersion: empty(kubernetesVersion) ? null : kubernetesVersion
    dnsPrefix: aksClusterName
    enableRBAC: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource aks 'Microsoft.ContainerService/managedClusters@2024-01-01' existing = {
  name: aksClusterName
}

// ---------------------------------------------------------------------------
// Game server node pool
// ---------------------------------------------------------------------------

resource gameSvrPool 'Microsoft.ContainerService/managedClusters/agentPools@2024-01-01' = {
  parent: aks
  name: 'gamesvr'
  properties: {
    vmSize: gameVmSize
    osType: 'Linux'
    mode: 'User'
    enableAutoScaling: true
    minCount: gameNodeMinCount
    maxCount: gameNodeMaxCount
    vnetSubnetID: aksSubnetId
    nodeLabels: {
      'workload-type': 'game-server'
    }
    nodeTaints: [
      'workload-type=game-server:NoSchedule'
    ]
  }
  dependsOn: [
    aksAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output aksClusterName string = aks.name
output aksClusterId string = aks.id
output aksIdentityPrincipalId string = aks.properties.identityProfile.kubeletidentity.objectId
output vnetId string = vnet.id
output aksSubnetId string = aksSubnetId
