@description('Project name used in resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('On-premises DNS server IPs for conditional forwarding')
param onPremDnsServers array = ['192.168.1.1']

@description('On-premises domain name to forward (must end with .)')
param forwardingDomain string = 'corp.contoso.com.'

@description('Owner tag value')
param owner string = 'Network-Team'

@description('Cost center tag value')
param costCenter string = 'Infrastructure'

@sealed()
type SplitDns = {
  publicZoneName: string
  publicZoneResourceGroup: string
  recordLabel: string
  frontDoorHostname: string
  gatewayPrivateIpv4: string
}
param splitDns SplitDns?

@sealed()
type HybridDns = {
  zoneName: string
  recordName: string
  ipv4Address: string
  workloadVnetId: string
}
param hybridDns HybridDns?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var resolverName = 'dnsresolver-${projectName}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var rulesetName = 'fwdruleset-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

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

resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'snet-dns-inbound'
        properties: {
          addressPrefix: '10.0.1.0/28'
          delegations: [
            {
              name: 'Microsoft.Network.dnsResolvers'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
      {
        name: 'snet-dns-outbound'
        properties: {
          addressPrefix: '10.0.2.0/28'
          delegations: [
            {
              name: 'Microsoft.Network.dnsResolvers'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
    ]
  }
}

module dnsResolverAvm 'br/public:avm/res/network/dns-resolver:0.5.8' = {
  name: 'avm-${uniqueString(deployment().name, resolverName, 'dnsResolver')}'
  params: {
    virtualNetworkResourceId: vnet.id
    name: resolverName
    location: location
    tags: commonTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource dnsResolver 'Microsoft.Network/dnsResolvers@2022-07-01' existing = {
  name: resolverName
}

resource inboundEndpoint 'Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01' = {
  name: 'inbound-ep'
  parent: dnsResolver
  location: location
  tags: commonTags
  properties: {
    ipConfigurations: [
      {
        privateIpAllocationMethod: 'Dynamic'
        subnet: {
          id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-dns-inbound')
        }
      }
    ]
  }
  dependsOn: [
    dnsResolverAvm
  ]
}

resource outboundEndpoint 'Microsoft.Network/dnsResolvers/outboundEndpoints@2022-07-01' = {
  name: 'outbound-ep'
  parent: dnsResolver
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-dns-outbound')
    }
  }
  dependsOn: [
    dnsResolverAvm
  ]
}

resource forwardingRuleset 'Microsoft.Network/dnsForwardingRulesets@2022-07-01' = {
  name: rulesetName
  location: location
  tags: commonTags
  properties: {
    dnsResolverOutboundEndpoints: [
      {
        id: outboundEndpoint.id
      }
    ]
  }
}

resource forwardingRule 'Microsoft.Network/dnsForwardingRulesets/forwardingRules@2022-07-01' = {
  name: 'rule-onprem-domain'
  parent: forwardingRuleset
  properties: {
    domainName: forwardingDomain
    forwardingRuleState: 'Enabled'
    targetDnsServers: [
      for ip in onPremDnsServers: {
        ipAddress: ip
        port: 53
      }
    ]
  }
}

resource vnetLink 'Microsoft.Network/dnsForwardingRulesets/virtualNetworkLinks@2022-07-01' = {
  name: 'vnetlink-hub'
  parent: forwardingRuleset
  properties: {
    virtualNetwork: {
      id: vnet.id
    }
  }
}

output dnsResolverId string = dnsResolver.id
output inboundEndpointId string = inboundEndpoint.id
output forwardingRulesetId string = forwardingRuleset.id
output logAnalyticsWorkspaceId string = logAnalytics.id

module hybridZone '../bicep/hybrid-zone.bicep' = if (hybridDns != null) {
  name: 'hybrid-zone-${uniqueString(resourceGroup().id, hybridDns!.zoneName)}'
  params: {
    zoneName: hybridDns!.zoneName
    recordName: hybridDns!.recordName
    ipv4Address: hybridDns!.ipv4Address
    resolverVnetId: vnet.id
    workloadVnetId: hybridDns!.workloadVnetId
    tags: commonTags
  }
}

resource workloadRulesetLink 'Microsoft.Network/dnsForwardingRulesets/virtualNetworkLinks@2022-07-01' = if (hybridDns != null) {
  name: 'vnetlink-workload'
  parent: forwardingRuleset
  properties: {
    virtualNetwork: { id: hybridDns!.workloadVnetId }
  }
}

module appDns '../bicep/./split-dns.bicep' = if (splitDns != null) {
  name: 'app-dns-${uniqueString(resourceGroup().id, splitDns!.recordLabel, splitDns!.publicZoneName)}'
  params: {
    publicZoneName: splitDns!.publicZoneName
    publicZoneResourceGroup: splitDns!.publicZoneResourceGroup
    recordLabel: splitDns!.recordLabel
    frontDoorHostname: splitDns!.frontDoorHostname
    gatewayPrivateIpv4: splitDns!.gatewayPrivateIpv4
    resolverVnetId: vnet.id
    tags: commonTags
  }
}
