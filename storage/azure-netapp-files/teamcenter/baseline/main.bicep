param name string
param location string = resourceGroup().location
param addressSpace string
param gatewayCidr string
param webCidr string
param enterpriseCidr string
param databaseCidr string
@minValue(1)
@maxValue(65535)
param enterprisePort int
param logAnalyticsWorkspaceId string
param tags object = {}

var resourceTags = union({ Environment: 'Production', Workload: 'Teamcenter', ManagedBy: 'Bicep', Owner: 'Engineering', CostCenter: 'PLM', DataClassification: 'Confidential' }, tags)
func tierPrefix(value string) string => contains(value, '.') && !contains(value, ':') && parseCidr(value).cidr >= 24 && parseCidr(value).network == first(split(value, '/'))
  ? value
  : fail('Supply a network-aligned IPv4 tier prefix of /24 or smaller.')
var tiers = [
  { name: 'web', prefix: tierPrefix(webCidr), caller: tierPrefix(gatewayCidr), port: 443 }
  { name: 'enterprise', prefix: tierPrefix(enterpriseCidr), caller: tierPrefix(webCidr), port: enterprisePort }
  { name: 'database', prefix: tierPrefix(databaseCidr), caller: tierPrefix(enterpriseCidr), port: 1433 }
]
resource groups 'Microsoft.Network/networkSecurityGroups@2024-05-01' = [for tier in tiers: {
  name: '${name}-${tier.name}'
  location: location
  tags: resourceTags
  properties: {
    securityRules: [for allow in [true, false]: {
      name: allow ? 'AllowTeamcenterCaller' : 'DenyOtherCallers'
      properties: {
        priority: allow ? 200 : 210
        direction: 'Inbound'
        access: allow ? 'Allow' : 'Deny'
        protocol: 'Tcp'
        sourcePortRange: '*'
        destinationPortRange: string(tier.port)
        sourceAddressPrefix: allow ? tier.caller : '*'
        destinationAddressPrefix: tier.prefix
      }
    }]
  }
}]
resource spoke 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: name
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: [addressSpace] }
    subnets: [for (tier, i) in tiers: {
      name: tier.name
      properties: { addressPrefix: tier.prefix, networkSecurityGroup: { id: groups[i].id } }
    }]
  }
}
resource monitoring 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for (tier, i) in tiers: {
  scope: groups[i]
  name: 'tier-security'
  properties: { workspaceId: logAnalyticsWorkspaceId, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
}]
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${name}-network-observer'
  location: location
  tags: resourceTags
}
var readerRole = 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
resource observer 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(spoke.id, readerRole, identity.id)
  scope: spoke
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', readerRole), principalType: 'ServicePrincipal', principalId: identity.properties.principalId }
}
output tierSubnetIds object = toObject(tiers, tier => tier.name, tier => '${spoke.id}/subnets/${tier.name}')
