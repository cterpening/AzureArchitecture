param name string
param tags object
param zones string[]
param existing bool
param hubId string
param appId string
param endpointId string
resource created 'Microsoft.Network/privateDnsZones@2024-06-01' = [for z in zones:if (!existing) {name:z,location:'global',tags:tags}]
resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' existing = [for z in zones:{name:z}]
var networks = concat([{name:'app',id:appId},{name:'endpoints',id:endpointId}],existing ? [] : [{name:'hub',id:hubId}])
var pairs=[for n in range(0,length(zones)*length(networks)):{
  idx:n / length(networks)
  name:networks[n % length(networks)].name
  id:networks[n % length(networks)].id
}]
resource links 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = [for p in pairs:{
  parent:zone[p.idx]
  name:'${name}-${p.name}'
  location:'global'
  tags:tags
  properties:{registrationEnabled:false,virtualNetwork:{id:p.id}}
  dependsOn:[created]
}]
output zoneIds array = [for (z,i) in zones:zone[i].id]
