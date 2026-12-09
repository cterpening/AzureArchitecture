// Azure Landing Zone Enterprise Scale — Bicep
// targetScope = resourceGroup (for the hub resources)
// Management groups require subscription or tenant scope; documented in ARCHITECTURE.md

targetScope = 'resourceGroup'

@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('Hub VNet CIDR')
param hubVnetCidr string = '10.0.0.0/16'

@description('Gateway subnet CIDR')
param gatewaySubnetCidr string = '10.0.0.0/27'

@description('Firewall subnet CIDR')
param firewallSubnetCidr string = '10.0.1.0/26'

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Platform'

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
var hubVnetName = 'vnet-hub-${projectName}-${resourceSuffix}'
var firewallPipName = 'pip-fw-${projectName}-${resourceSuffix}'
var firewallName = 'fw-${projectName}-${environment}-${resourceSuffix}'

// Log Analytics (management)
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Hub VNet
module hubVnetAvm 'br/public:avm/res/network/virtual-network:0.10.2' = {
  name: 'avm-${uniqueString(deployment().name, hubVnetName, 'hubVnet')}'
  params: {
    addressPrefixes: [hubVnetCidr]
    subnets: [
      { name: 'GatewaySubnet', addressPrefix: gatewaySubnetCidr }
      { name: 'AzureFirewallSubnet', addressPrefix: firewallSubnetCidr }
    ]
    name: hubVnetName
    location: location
    tags: commonTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-04-01' existing = {
  name: hubVnetName
}

// Azure Firewall Public IP
resource firewallPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: firewallPipName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Azure Firewall
resource firewall 'Microsoft.Network/azureFirewalls@2023-04-01' = {
  name: firewallName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Standard'
    }
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: '${hubVnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: firewallPip.id
          }
        }
      }
    ]
  }
  dependsOn: [
    hubVnetAvm
  ]
}

// Diagnostic settings
resource firewallDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-fw-${resourceSuffix}'
  scope: firewall
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AzureFirewallApplicationRule'
        enabled: true
      }
      {
        category: 'AzureFirewallNetworkRule'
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
}

output hubVnetId string = hubVnet.id
output firewallPrivateIp string = firewall.properties.ipConfigurations[0].properties.privateIPAddress
output logAnalyticsWorkspaceId string = logAnalytics.id
