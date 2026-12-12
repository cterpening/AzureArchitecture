param hubName string
param spokes {name:string,id:string}[]
resource hub 'Microsoft.Network/virtualNetworks@2024-05-01' existing = {name:hubName}
@batchSize(1)
resource peers 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = [for spoke in spokes:{
  parent:hub
  name:'to-${spoke.name}'
  properties:{remoteVirtualNetwork:{id:spoke.id},allowVirtualNetworkAccess:true,allowForwardedTraffic:true,allowGatewayTransit:true}
}]
