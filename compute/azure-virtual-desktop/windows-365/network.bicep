@description('Tenant-specific object ID of the Windows 365 first-party enterprise application.')
param windows365PrincipalId string
param vnetPrefix string = '10.42.0.0/16'
param cloudPcPrefix string = '10.42.1.0/24'
param dnsServers array = []
@description('Set false when Windows 365 already has subscription Reader.')
param assignSubscriptionReader bool = true

resource egressIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-cloud-pc-egress'
  location: resourceGroup().location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}
resource nat 'Microsoft.Network/natGateways@2024-05-01' = {
  name: 'nat-cloud-pc'
  location: resourceGroup().location
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: egressIp.id }] }
}
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-cloud-pc'
  location: resourceGroup().location
  properties: {
    addressSpace: { addressPrefixes: [vnetPrefix] }
    dhcpOptions: { dnsServers: dnsServers }
    subnets: [{
      name: 'snet-cloud-pc'
      properties: {
        addressPrefix: cloudPcPrefix
        defaultOutboundAccess: false
        natGateway: { id: nat.id }
      }
    }]
  }
}
var nicRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1f135831-5bbe-4924-9016-264044c00788')
var networkRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7eabc9a4-85f7-4f71-b8ab-75daaccc1033')
resource nics 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, windows365PrincipalId, nicRole)
  properties: { principalId: windows365PrincipalId, principalType: 'ServicePrincipal', roleDefinitionId: nicRole }
}
resource netUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: vnet
  name: guid(vnet.id, windows365PrincipalId, networkRole)
  properties: { principalId: windows365PrincipalId, principalType: 'ServicePrincipal', roleDefinitionId: networkRole }
}
module reader 'reader.bicep' = if (assignSubscriptionReader) {
  scope: subscription()
  name: 'w365-reader-${uniqueString(windows365PrincipalId)}'
  params: { principalId: windows365PrincipalId }
}
output network object = {
  subscriptionId: subscription().subscriptionId
  resourceGroupId: resourceGroup().id
  virtualNetworkId: vnet.id
  subnetId: '${vnet.id}/subnets/snet-cloud-pc'
}
