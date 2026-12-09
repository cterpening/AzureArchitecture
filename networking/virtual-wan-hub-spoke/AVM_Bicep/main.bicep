@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Hub address prefix (/23 minimum required by vWAN)')
param hubAddressPrefix string = '10.0.0.0/23'

@description('Workload-A spoke VNet CIDR')
param spokeACidr string = '10.1.0.0/24'

@description('Workload-B spoke VNet CIDR')
param spokeBCidr string = '10.2.0.0/24'

@description('Deploy Azure Firewall in hub')
param deployFirewall bool = false

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var vwanName = 'vwan-${projectName}-${resourceSuffix}'
var vhubName = 'vhub-${projectName}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

module virtualWanAvm 'br/public:avm/res/network/virtual-wan:0.4.3' = {
  name: 'avm-${uniqueString(deployment().name, vwanName, 'virtualWan')}'
  params: {
    name: vwanName
    location: location
    tags: commonTags
    type: 'Standard'
    allowBranchToBranchTraffic: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource virtualWan 'Microsoft.Network/virtualWans@2023-04-01' existing = {
  name: vwanName
}

resource virtualHub 'Microsoft.Network/virtualHubs@2023-04-01' = {
  name: vhubName
  location: location
  tags: commonTags
  properties: {
    virtualWan: { id: virtualWan.id }
    addressPrefix: hubAddressPrefix
    sku: 'Standard'
  }
  dependsOn: [
    virtualWanAvm
  ]
}

resource spokeAVnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-${projectName}-workloada-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: [spokeACidr] }
  }
}

resource spokeBVnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-${projectName}-workloadb-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: [spokeBCidr] }
  }
}

resource connSpokeA 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2023-04-01' = {
  name: 'conn-workloada'
  parent: virtualHub
  properties: {
    remoteVirtualNetwork: { id: spokeAVnet.id }
    enableInternetSecurity: true
  }
}

resource connSpokeB 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2023-04-01' = {
  name: 'conn-workloadb'
  parent: virtualHub
  properties: {
    remoteVirtualNetwork: { id: spokeBVnet.id }
    enableInternetSecurity: true
  }
}

resource hubFirewallPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = if (deployFirewall) {
  name: 'pip-fw-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource hubFirewall 'Microsoft.Network/azureFirewalls@2023-04-01' = if (deployFirewall) {
  name: 'afw-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'AZFW_Hub'
      tier: 'Standard'
    }
    virtualHub: { id: virtualHub.id }
    hubIPAddresses: {
      publicIPs: {
        count: 1
      }
    }
  }
}

output virtualWanId string = virtualWan.id
output virtualHubId string = virtualHub.id
output virtualHubName string = virtualHub.name
output spokeAVnetId string = spokeAVnet.id
output spokeBVnetId string = spokeBVnet.id
output logAnalyticsWorkspaceId string = logAnalytics.id
