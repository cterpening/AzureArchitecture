param name string
param index int
param location string
param start int
param count int
param tags object
param workspaceId string
var aggregate=cidrSubnet('10.0.0.0/14',16,index)
resource spokes 'Microsoft.Network/virtualNetworks@2024-05-01' = [for n in range(start,count):{
  name:'vnet-${name}-hub${index+1}-${padLeft(string(n+1),3,'0')}'
  location:location
  tags:tags
  properties:{
    addressSpace:{addressPrefixes:[cidrSubnet(aggregate,25,n)]}
    subnets:[{name:'workloads',properties:{addressPrefix:cidrSubnet(cidrSubnet(aggregate,25,n),26,0)}}]
  }
}]
output ids array=[for n in range(0,count):spokes[n].id]
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for n in range(0,count):{
  scope:spokes[n]
  name:'spoke-metrics'
  properties:{workspaceId:workspaceId,metrics:[{category:'AllMetrics',enabled:true}]}
}]
