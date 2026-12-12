@minLength(5)
@maxLength(28)
param registryPrefix string
param location string = resourceGroup().location
param endpointSubnetId string
param registryDnsZoneId string
param workspaceId string
param kubeletPrincipalId string
type credential = {
  issuer: string
  subject: string
}
param federation {
  build: credential
  promote: credential
}
param tags object = {}
var resourceTags = union({
  Environment: 'dev'
  Workload: 'aks-supply-chain'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var stages = ['quarantine', 'approved']
var identities = ['build', 'promote']
var validFederation = federation.build.issuer != federation.promote.issuer || federation.build.subject != federation.promote.subject
resource registries 'Microsoft.ContainerRegistry/registries@2025-11-01' = [for stage in stages: {
  name: '${registryPrefix}${stage}'
  location: location
  tags: resourceTags
  sku: { name: 'Premium' }
  properties: { adminUserEnabled: false, publicNetworkAccess: 'Disabled', networkRuleBypassOptions: 'None', roleAssignmentMode: 'LegacyRegistryPermissions' }
}]
resource endpoints 'Microsoft.Network/privateEndpoints@2024-05-01' = [for (stage, i) in stages: {
  name: 'pe-${registryPrefix}${stage}'
  location: location
  tags: resourceTags
  properties: {
    subnet: { id: endpointSubnetId }
    privateLinkServiceConnections: [{
      name: 'registry'
      properties: { privateLinkServiceId: registries[i].id, groupIds: ['registry'] }
    }]
  }
}]
resource zones 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = [for (stage, i) in stages: {
  parent: endpoints[i]
  name: 'registry'
  properties: { privateDnsZoneConfigs: [{ name: 'registry', properties: { privateDnsZoneId: registryDnsZoneId } }] }
}]
resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for (stage, i) in stages: {
  scope: registries[i]
  name: 'registry-audit'
  properties: {
    workspaceId: workspaceId
    logs: [
      { category: 'ContainerRegistryLoginEvents', enabled: true }
      { category: 'ContainerRegistryRepositoryEvents', enabled: true }
    ]
  }
}]
resource pipeline 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [for name in identities: {
  name: 'id-${registryPrefix}-${name}'
  location: location
  tags: resourceTags
}]
resource federated 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = [for (name, i) in identities: {
  parent: pipeline[i]
  name: 'azure-devops'
  properties: {
    issuer: validFederation ? federation[name].issuer : fail('Use separate build and promotion federated credentials')
    subject: federation[name].subject
    audiences: ['api://AzureADTokenExchange']
  }
}]
var pull = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
var push = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '8311e382-0749-4cb8-b61a-304f252e45ec')
var assignments = [
  { target: 0, identity: 0, actor: 'build', role: push }
  { target: 0, identity: 1, actor: 'promote', role: pull }
  { target: 1, identity: 1, actor: 'promote', role: push }
  { target: 1, identity: 0, actor: 'kubelet', role: pull }
]
resource roles 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for a in assignments: {
  scope: registries[a.target]
  name: guid(registries[a.target].id, a.role, a.actor == 'kubelet' ? kubeletPrincipalId : pipeline[a.identity].id)
  properties: {
    roleDefinitionId: a.role
    principalType: 'ServicePrincipal'
    principalId: a.actor == 'kubelet' ? kubeletPrincipalId : pipeline[a.identity].properties.principalId
  }
}]
output approvedRegistry string = registries[1].properties.loginServer
output quarantineRegistry string = registries[0].properties.loginServer
output promoterPrincipal string = pipeline[1].properties.principalId
output serviceConnectionClientIds object = { build: pipeline[0].properties.clientId, promote: pipeline[1].properties.clientId }
