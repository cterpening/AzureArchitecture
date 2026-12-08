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

resource aks 'Microsoft.ContainerService/managedClusters@2024-01-01' = {
  name: aksClusterName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    ...(empty(kubernetesVersion) ? {} : { kubernetesVersion: kubernetesVersion })
    dnsPrefix: aksClusterName
    enableRBAC: true
    agentPoolProfiles: [
      {
        name: 'system'
        count: 2
        vmSize: systemVmSize
        osType: 'Linux'
        mode: 'System'
        vnetSubnetID: aksSubnetId
      }
    ]
    networkProfile: {
      networkPlugin: 'azure'
      networkPolicy: 'azure'
    }
    addonProfiles: {
      omsagent: {
        enabled: true
        config: {
          logAnalyticsWorkspaceResourceID: logAnalyticsWorkspaceId
        }
      }
      azurepolicy: {
        enabled: true
      }
    }
  }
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
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output aksClusterName string = aks.name
output aksClusterId string = aks.id
output aksIdentityPrincipalId string = aks.properties.identityProfile.kubeletidentity.objectId
output vnetId string = vnet.id
output aksSubnetId string = aksSubnetId
