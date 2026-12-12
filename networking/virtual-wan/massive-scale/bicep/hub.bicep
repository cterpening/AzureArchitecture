param name string
param index int
param location string
param wanId string
param workspaceId string
param workloadSubscriptionId string
param sshPublicKey string
param peers {primary:string,backup:string}
param spokesPerHub int
param tags object
var key='hub${index+1}'
var aggregate=cidrSubnet('10.0.0.0/14',16,index)
var securityCidr=cidrSubnet('10.65.0.0/16',24,index)
var frontend=cidrHost(securityCidr,3)
resource hub 'Microsoft.Network/virtualHubs@2024-05-01' = {
  name:'${name}-${key}'
  location:location
  tags:tags
  properties:{addressPrefix:cidrSubnet('10.64.0.0/16',23,index),virtualWan:{id:wanId},sku:'Standard',virtualRouterAutoScaleConfiguration:{minCapacity:2},hubRoutingPreference:'ExpressRoute'}
}
resource gateway 'Microsoft.Network/expressRouteGateways@2024-05-01' = {
  name:'er-${name}-${key}'
  location:location
  tags:tags
  properties:{virtualHub:{id:hub.id},autoScaleConfiguration:{bounds:{min:2}}}
}
module inspection './inspection.bicep'={
  name:'inspection-${key}'
  params:{suffix:'${name}-${key}',location:location,aggregate:aggregate,securityCidr:securityCidr,frontend:frontend,sshPublicKey:sshPublicKey,tags:tags,workspaceId:workspaceId}
}
var defaultId='${hub.id}/hubRouteTables/defaultRouteTable'
resource secTable 'Microsoft.Network/virtualHubs/hubRouteTables@2024-05-01' = {
  parent:hub
  name:'security'
  properties:{labels:['AllSecuritySpokes','${key}SecuritySpokes'],routes:[]}
}
resource security 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2025-05-01' = {
  parent:hub
  name:'to-security'
  properties:{
    remoteVirtualNetwork:{id:inspection.outputs.securityVnetId}
    enableInternetSecurity:false
    routingConfiguration:{
      associatedRouteTable:{id:secTable.id}
      propagatedRouteTables:{ids:[{id:defaultId}],labels:['AllWorkloadSpokes','${key}SecuritySpokes']}
      vnetRoutes:{
        staticRoutes:[{name:'to-inspection',addressPrefixes:['0.0.0.0/0','172.16.0.0/16',aggregate],nextHopIpAddress:frontend}]
        staticRoutesConfig:{propagateStaticRoutes:false}
      }
    }
  }
}
resource defaultTable 'Microsoft.Network/virtualHubs/hubRouteTables@2024-05-01' = {
  parent:hub
  name:'defaultRouteTable'
  properties:{labels:['default'],routes:[{name:'local-workloads-via-inspection',destinationType:'CIDR',destinations:[aggregate],nextHopType:'ResourceId',nextHop:security.id}]}
}
resource workTable 'Microsoft.Network/virtualHubs/hubRouteTables@2024-05-01' = {
  parent:hub
  name:'workload'
  properties:{labels:['AllWorkloadSpokes'],routes:[{name:'branch-and-internet-via-inspection',destinationType:'CIDR',destinations:['0.0.0.0/0','172.16.0.0/16'],nextHopType:'ResourceId',nextHop:security.id}]}
}
@batchSize(1)
resource circuits 'Microsoft.Network/expressRouteGateways/expressRouteConnections@2024-05-01' = [for role in ['primary','backup']:{
  parent:gateway
  name:'${key}-${role}'
  properties:{
    expressRouteCircuitPeering:{id:role=='primary' ? peers.primary : peers.backup}
    routingWeight:role=='primary' ? 200 : 100
    enableInternetSecurity:false
    routingConfiguration:{
      associatedRouteTable:{id:defaultTable.id}
      propagatedRouteTables:{ids:[{id:defaultTable.id},{id:secTable.id}],labels:[]}
    }
  }
}]
@batchSize(1)
resource workloads 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2024-05-01' = [for n in range(0,spokesPerHub):{
  parent:hub
  name:'to-${key}-${padLeft(string(n+1),3,'0')}'
  properties:{
    remoteVirtualNetwork:{id:resourceId(workloadSubscriptionId,'rg-${name}-workloads','Microsoft.Network/virtualNetworks','vnet-${name}-${key}-${padLeft(string(n+1),3,'0')}')}
    enableInternetSecurity:true
    routingConfiguration:{associatedRouteTable:{id:workTable.id},propagatedRouteTables:{ids:[{id:secTable.id}],labels:['AllWorkloadSpokes','AllSecuritySpokes']}}
  }
}]
output inspectionAddress string=frontend
