param name string = 'private-origin'
param location string = 'eastus2'
@minLength(36)
@maxLength(36)
param adminGroupId string
param tags object = {}
var resourceTags = union({
  Environment: 'dev'
  Workload: 'aks-front-door-origin'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var nodeGroup = 'rg-${name}-nodes'
var networkId = resourceId('Microsoft.Network/virtualNetworks', 'vnet-${name}')
resource publicIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'egress-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}
resource nat 'Microsoft.Network/natGateways@2024-05-01' = {
  name: 'nat-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: publicIp.id }] }
}
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${name}'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: ['10.77.0.0/16'] }
    subnets: [
      { name: 'api-server', properties: { addressPrefix: '10.77.1.0/27', delegations: [{ name: 'apiserver', properties: { serviceName: 'Microsoft.ContainerService/managedClusters' } }] } }
      { name: 'ingress', properties: { addressPrefix: '10.77.2.0/24' } }
      { name: 'privatelink', properties: { addressPrefix: '10.77.3.0/24', privateLinkServiceNetworkPolicies: 'Disabled' } }
      { name: 'system', properties: { addressPrefix: '10.77.4.0/24', natGateway: { id: nat.id } } }
      { name: 'apps', properties: { addressPrefix: '10.77.8.0/22', natGateway: { id: nat.id } } }
    ]
  }
}
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${name}-cluster'
  location: location
  tags: resourceTags
}
var role = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4d97b98b-1d4f-4787-a291-c67834d212e7')
resource network 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(networkId, identity.id, role)
  scope: vnet
  properties: { roleDefinitionId: role, principalId: identity.properties.principalId, principalType: 'ServicePrincipal' }
}
resource aks 'Microsoft.ContainerService/managedClusters@2025-05-01' = {
  name: 'aks-${name}'
  location: location
  tags: resourceTags
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identity.id}': {} } }
  properties: {
    dnsPrefix: name
    nodeResourceGroup: nodeGroup
    enableRBAC: true
    disableLocalAccounts: true
    aadProfile: { managed: true, enableAzureRBAC: false, adminGroupObjectIDs: [adminGroupId] }
    apiServerAccessProfile: { enablePrivateCluster: true, enablePrivateClusterPublicFQDN: false, enableVnetIntegration: true, subnetId: '${vnet.id}/subnets/api-server' }
    agentPoolProfiles: [
      { name: 'system', vmSize: 'Standard_D4s_v5', count: 2, mode: 'System', osType: 'Linux', type: 'VirtualMachineScaleSets', vnetSubnetID: '${vnet.id}/subnets/system', nodeTaints: ['CriticalAddonsOnly=true:NoSchedule'] }
      { name: 'apps', vmSize: 'Standard_D4s_v5', count: 2, mode: 'User', osType: 'Linux', type: 'VirtualMachineScaleSets', vnetSubnetID: '${vnet.id}/subnets/apps' }
    ]
    networkProfile: {
      networkPlugin: 'azure'
      networkPluginMode: 'overlay'
      networkPolicy: 'calico'
      outboundType: 'userAssignedNATGateway'
      loadBalancerSku: 'standard'
      podCidr: '10.80.0.0/16'
      serviceCidr: '10.82.0.0/16'
      dnsServiceIP: '10.82.0.10'
    }
  }
  dependsOn: [network]
}
resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${name}-aks'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'control-plane'
  scope: aks
  properties: { workspaceId: logs.id, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
}
output plsName string = 'pls-${name}'
output expectedPlsId string = resourceId(nodeGroup, 'Microsoft.Network/privateLinkServices', 'pls-${name}')
output privateLinkRegion string = location
