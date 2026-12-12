@minLength(3)
@maxLength(11)
param name string = 'largewan'
@minLength(2)
@maxLength(2)
param regions string[]
param workloadSubscriptionId string
param sshPublicKey string
@minValue(1)
@maxValue(495)
param spokesPerHub int=2
@minLength(4)
@maxLength(4)
param circuitPeerings {primary:string,backup:string}[]
param tags object={}
var resourceTags=union({Environment:'dev',Workload:'massive-scale-wan',ManagedBy:'Bicep',Owner:'platform-team',CostCenter:'unassigned',DataClassification:'Internal'},tags)
var ports=concat(map(circuitPeerings,p=>toLower(p.primary)),map(circuitPeerings,p=>toLower(p.backup)))
var valid=length(union(ports,[]))==8 && length(filter(ports,p=> startsWith(p,'/subscriptions/') && contains(p,'/providers/microsoft.network/expressroutecircuits/') && endsWith(p,'/peerings/azureprivatepeering')))==8 && toLower(regions[0])!=toLower(regions[1])
resource wan 'Microsoft.Network/virtualWans@2024-05-01' = {
  name:valid ? 'wan-${name}' : fail('Supply two distinct regions and eight dedicated ExpressRoute private peering IDs.')
  location:regions[0]
  tags:resourceTags
  properties:{type:'Standard',allowBranchToBranchTraffic:true}
}
resource log 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name:'log-${name}-wan'
  location:regions[0]
  tags:resourceTags
  properties:{sku:{name:'PerGB2018'},retentionInDays:30}
}
module hubs './hub.bicep' = [for i in range(0,4):{
  name:'connectivity-hub${i+1}'
  params:{
    name:name
    index:i
    location:regions[i / 2]
    wanId:wan.id
    workspaceId:log.id
    workloadSubscriptionId:workloadSubscriptionId
    sshPublicKey:sshPublicKey
    peers:circuitPeerings[i]
    spokesPerHub:spokesPerHub
    tags:resourceTags
  }
}]
output inspectionAddresses array=[for i in range(0,4):hubs[i].outputs.inspectionAddress]
