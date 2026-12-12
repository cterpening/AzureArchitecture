param location string = resourceGroup().location
param environment string = 'dev'
@description('Exact lowercase DNS names that workloads may reach over HTTPS. Omit wildcards, schemes, paths and ports.')
param workloadHttpsHosts string[] = []
param enableMonitoring bool = true
@description('Create one dedicated NVIDIA T4 user node with AKS-installed drivers.')
param enableGpuInference bool = false

type silkPlacement = {
  sourceSqlIp: string
  cloneSqlIp: string
  zone: '1' | '2' | '3'
}
@description('Optional private SQL endpoints and availability zone of the Silk Echo clone.')
param silkPlacementConfig silkPlacement?

func privateIp(ip string) bool => startsWith(ip, '10.') || startsWith(ip, '192.168.') || (startsWith(ip, '172.') && int(split(ip, '.')[1]) >= 16 && int(split(ip, '.')[1]) <= 31)
var silkIps = silkPlacementConfig == null ? {} : {
  source: silkPlacementConfig!.sourceSqlIp != silkPlacementConfig!.cloneSqlIp && privateIp(silkPlacementConfig!.sourceSqlIp) ? parseCidr('${silkPlacementConfig!.sourceSqlIp}/32').network : fail('Use different private source and clone IPs.')
  clone: privateIp(silkPlacementConfig!.cloneSqlIp) ? parseCidr('${silkPlacementConfig!.cloneSqlIp}/32').network : fail('Use a private clone IP.')
}

var prefix = 'aks-egress-${environment}'
var nodePrefix = '10.61.1.0/24'
func validCharacters(label string) bool => empty(filter(range(0, length(label)), index => !contains('abcdefghijklmnopqrstuvwxyz0123456789-', substring(label, index, 1))))
func validLabel(label string) bool => !empty(label) && length(label) <= 63 && !startsWith(label, '-') && !endsWith(label, '-') && validCharacters(label)

var invalidHosts = filter(workloadHttpsHosts, host => length(host) > 253 || host != toLower(host) || !contains(host, '.') || !empty(filter(split(host, '.'), label => !validLabel(label))))
var exactHosts = empty(invalidHosts) ? workloadHttpsHosts : fail('Supply exact lowercase DNS hostnames without wildcards, schemes, paths or ports.')
var tags = {
  Environment: environment
  Workload: 'aks-firewall-egress'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
  ManagedBy: 'Bicep'
}

resource hub 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${prefix}-hub'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.60.0.0/16'] }
    subnets: [{ name: 'AzureFirewallSubnet', properties: { addressPrefix: '10.60.0.0/26' } }]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-${prefix}-fw'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource policy 'Microsoft.Network/firewallPolicies@2024-05-01' = {
  name: 'policy-${prefix}'
  location: location
  tags: tags
  properties: { sku: { tier: 'Standard' } }
}

resource rules 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2024-05-01' = {
  parent: policy
  name: 'aks-egress'
  properties: {
    priority: 100
    ruleCollections: [
      ...map(items(silkIps), endpoint => {
        name: 'silk-${endpoint.key}'
        priority: endpoint.key == 'source' ? 110 : 111
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        action: { type: endpoint.key == 'source' ? 'Deny' : 'Allow' }
        rules: [{
          name: 'sql-${endpoint.key}'
          ruleType: 'NetworkRule'
          ipProtocols: ['TCP']
          sourceAddresses: [nodePrefix]
          destinationAddresses: [endpoint.value]
          destinationPorts: ['1433']
        }]
      })
      {
        name: 'node-egress'
        priority: 100
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        action: { type: 'Allow' }
        rules: [
          {
            name: 'aks-platform'
            ruleType: 'ApplicationRule'
            sourceAddresses: [nodePrefix]
            fqdnTags: ['AzureKubernetesService']
            protocols: [{ protocolType: 'Http', port: 80 }, { protocolType: 'Https', port: 443 }]
          }
          ...(enableGpuInference ? [
            {
              name: 'gpu-driver-https'
              ruleType: 'ApplicationRule'
              sourceAddresses: [nodePrefix]
              targetFqdns: ['nvidia.github.io', 'us.download.nvidia.com', 'download.docker.com']
              protocols: [{ protocolType: 'Https', port: 443 }]
            }
          ] : [])
          ...(empty(exactHosts) ? [] : [
            {
              name: 'workload-https'
              ruleType: 'ApplicationRule'
              sourceAddresses: [nodePrefix]
              targetFqdns: exactHosts
              protocols: [{ protocolType: 'Https', port: 443 }]
            }
          ])
        ]
      }
    ]
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2024-05-01' = {
  name: 'afw-${prefix}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'AZFW_VNet', tier: 'Standard' }
    firewallPolicy: { id: policy.id }
    ipConfigurations: [
      {
        name: 'egress'
        properties: {
          subnet: { id: '${hub.id}/subnets/AzureFirewallSubnet' }
          publicIPAddress: { id: pip.id }
        }
      }
    ]
  }
}

resource routeTable 'Microsoft.Network/routeTables@2024-05-01' = {
  name: 'rt-${prefix}-nodes'
  location: location
  tags: tags
  properties: {
    disableBgpRoutePropagation: true
    routes: [
      ...map(items(silkIps), endpoint => {
        name: 'silk-${endpoint.key}'
        properties: {
          addressPrefix: '${endpoint.value}/32'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress
        }
      })
      {
        name: 'default-to-hub'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress
        }
      }
    ]
  }
}

resource spoke 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${prefix}-spoke'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.61.0.0/16'] }
    subnets: [
      { name: 'snet-aks', properties: { addressPrefix: nodePrefix, routeTable: { id: routeTable.id } } }
    ]
  }
}

resource hubToSpoke 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: hub
  name: 'hub-to-spoke'
  properties: {
    remoteVirtualNetwork: { id: spoke.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
}

resource spokeToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: spoke
  name: 'spoke-to-hub'
  properties: {
    remoteVirtualNetwork: { id: hub.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
  dependsOn: [hubToSpoke]
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${prefix}'
  location: location
  tags: tags
}

var networkContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4d97b98b-1d4f-4787-a291-c67834d212e7')

resource spokeRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: spoke
  name: guid(spoke.id, identity.id, networkContributor)
  properties: {
    roleDefinitionId: networkContributor
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource routeRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: routeTable
  name: guid(routeTable.id, identity.id, networkContributor)
  properties: {
    roleDefinitionId: networkContributor
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource cluster 'Microsoft.ContainerService/managedClusters@2025-02-01' = {
  name: prefix
  location: location
  tags: tags
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identity.id}': {} } }
  properties: {
    dnsPrefix: prefix
    enableRBAC: true
    disableLocalAccounts: true
    aadProfile: { managed: true, enableAzureRBAC: true, tenantID: subscription().tenantId }
    apiServerAccessProfile: { enablePrivateCluster: true, enablePrivateClusterPublicFQDN: false }
    agentPoolProfiles: [
      {
        name: 'system'
        count: 2
        vmSize: 'Standard_D4s_v5'
        type: 'VirtualMachineScaleSets'
        mode: 'System'
        osType: 'Linux'
        vnetSubnetID: '${spoke.id}/subnets/snet-aks'
      }
    ]
    networkProfile: {
      networkPlugin: 'azure'
      networkPluginMode: 'overlay'
      outboundType: 'userDefinedRouting'
      loadBalancerSku: 'standard'
      podCidr: '10.244.0.0/16'
      serviceCidr: '10.96.0.0/16'
      dnsServiceIP: '10.96.0.10'
    }
  }
  dependsOn: [spokeToHub, rules, spokeRole, routeRole]
}

resource gpu 'Microsoft.ContainerService/managedClusters/agentPools@2025-08-01' = if (enableGpuInference) {
  parent: cluster
  name: 'gput4'
  properties: {
    count: 1
    vmSize: 'Standard_NC4as_T4_v3'
    type: 'VirtualMachineScaleSets'
    mode: 'User'
    osType: 'Linux'
    osSKU: 'Ubuntu'
    gpuProfile: { driver: 'Install' }
    vnetSubnetID: '${spoke.id}/subnets/snet-aks'
    nodeLabels: { accelerator: 'nvidia-gpu' }
    nodeTaints: ['nvidia.com/gpu=true:NoSchedule']
    tags: tags
  }
}

resource silkPool 'Microsoft.ContainerService/managedClusters/agentPools@2025-02-01' = if (silkPlacementConfig != null) {
  parent: cluster
  name: 'silkinfer'
  properties: {
    count: 1
    vmSize: 'Standard_D4s_v5'
    mode: 'User'
    osType: 'Linux'
    osSKU: 'Ubuntu'
    type: 'VirtualMachineScaleSets'
    vnetSubnetID: '${spoke.id}/subnets/snet-aks'
    availabilityZones: [silkPlacementConfig!.zone]
    nodeLabels: { workload: 'silk-inference' }
    nodeTaints: ['workload=silk-inference:NoSchedule']
    tags: tags
  }
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-${prefix}'
  location: location
  tags: tags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'firewall-applications'
  scope: firewall
  properties: {
    workspaceId: workspace!.id
    logAnalyticsDestinationType: 'Dedicated'
    logs: [
      { category: 'AZFWApplicationRule', enabled: true }
      ...(silkPlacementConfig == null ? [] : [{ category: 'AZFWNetworkRule', enabled: true }])
    ]
  }
}

output clusterName string = cluster.name
output resourceGroupName string = resourceGroup().name
output firewallPublicIp string = pip.properties.ipAddress
