@minLength(4)
@maxLength(24)
param name string = 'tenant-gateway'
param location string = resourceGroup().location
@description('Object ID of the Microsoft Entra group that administers the cluster.')
@minLength(36)
@maxLength(36)
param adminGroupId string
param tags object = {}
var resourceTags = union({
  Environment: 'dev'
  Workload: 'multitenant-gateway'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var networkContributor = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4d97b98b-1d4f-4787-a291-c67834d212e7')
var configurationManager = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'fbc52c3f-28ad-4303-a892-8a056630b8f1')
var nodeGroup = 'rg-${name}-nodes'
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${name}'
  location: location
  tags: resourceTags
  properties: { addressSpace: { addressPrefixes: ['10.85.0.0/16'] } }
}
resource nodes 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: vnet
  name: 'nodes'
  properties: { addressPrefix: '10.85.4.0/22' }
}
resource gatewaySubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: vnet
  name: 'gateway'
  properties: {
    addressPrefix: '10.85.2.0/24'
    delegations: [{ name: 'application-gateway', properties: { serviceName: 'Microsoft.ServiceNetworking/trafficControllers' } }]
  }
  dependsOn: [nodes]
}
resource clusterId 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${name}-cluster'
  location: location
  tags: resourceTags
}
resource nodeNetwork 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: nodes
  name: guid(nodes.id, clusterId.id, networkContributor)
  properties: { roleDefinitionId: networkContributor, principalId: clusterId.properties.principalId, principalType: 'ServicePrincipal' }
}
resource aks 'Microsoft.ContainerService/managedClusters@2025-05-01' = {
  name: 'aks-${name}'
  location: location
  tags: resourceTags
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${clusterId.id}': {} } }
  properties: {
    dnsPrefix: name
    nodeResourceGroup: nodeGroup
    enableRBAC: true
    disableLocalAccounts: true
    aadProfile: { managed: true, enableAzureRBAC: false, adminGroupObjectIDs: [adminGroupId] }
    apiServerAccessProfile: { enablePrivateCluster: true, enablePrivateClusterPublicFQDN: false }
    oidcIssuerProfile: { enabled: true }
    securityProfile: { workloadIdentity: { enabled: true } }
    agentPoolProfiles: [{ name: 'system', vmSize: 'Standard_D4s_v5', count: 2, maxPods: 30, vnetSubnetID: nodes.id, mode: 'System', osType: 'Linux', type: 'VirtualMachineScaleSets' }]
    networkProfile: { networkPlugin: 'azure', networkPolicy: 'calico', serviceCidr: '10.92.0.0/16', dnsServiceIP: '10.92.0.10', loadBalancerSku: 'standard' }
  }
  dependsOn: [nodeNetwork]
}
resource controller 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${name}-alb'
  location: location
  tags: resourceTags
}
resource credential 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: controller
  name: 'alb-controller'
  properties: { issuer: aks.properties.oidcIssuerProfile.issuerURL, subject: 'system:serviceaccount:azure-alb-system:alb-controller-sa', audiences: ['api://AzureADTokenExchange'] }
}
resource manager 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, controller.id, configurationManager)
  properties: { principalId: controller.properties.principalId, principalType: 'ServicePrincipal', roleDefinitionId: configurationManager }
}
resource controllerSubnet 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(gatewaySubnet.id, controller.id, networkContributor)
  scope: gatewaySubnet
  properties: { principalId: controller.properties.principalId, principalType: 'ServicePrincipal', roleDefinitionId: networkContributor }
}
module nodeReader 'node-reader.bicep' = {
  name: 'alb-read-${uniqueString(controller.id)}'
  scope: resourceGroup(nodeGroup)
  params: { principalId: controller.properties.principalId, identityResourceId: controller.id }
  dependsOn: [aks]
}
resource agc 'Microsoft.ServiceNetworking/trafficControllers@2025-01-01' = {
  name: 'agc-${name}'
  location: location
  properties: {}
  tags: resourceTags
}
resource frontend 'Microsoft.ServiceNetworking/trafficControllers/frontends@2025-01-01' = {
  parent: agc
  name: 'public'
  location: location
  properties: {}
  tags: resourceTags
}
resource association 'Microsoft.ServiceNetworking/trafficControllers/associations@2025-01-01' = {
  parent: agc
  name: 'gateway'
  location: location
  properties: { associationType: 'subnets', subnet: { id: gatewaySubnet.id } }
  tags: resourceTags
}
resource waf 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' = {
  name: 'waf-${name}'
  location: location
  tags: resourceTags
  properties: {
    policySettings: { state: 'Enabled', mode: 'Prevention' }
    managedRules: { managedRuleSets: [{ ruleSetType: 'Microsoft_DefaultRuleSet', ruleSetVersion: '2.1' }] }
  }
}
resource security 'Microsoft.ServiceNetworking/trafficControllers/securityPolicies@2025-01-01' = {
  parent: agc
  name: 'waf'
  location: location
  tags: resourceTags
  properties: { wafPolicy: { id: waf.id } }
}
resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${name}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
var logging = { workspaceId: logs.id, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
resource agcLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'platform-logs'
  scope: agc
  properties: logging
}
resource aksLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'platform-logs'
  scope: aks
  properties: logging
}
output gatewayId string = agc.id
output frontendHostname string = frontend.properties.fqdn
output wafId string = waf.id
output controllerClientId string = controller.properties.clientId
