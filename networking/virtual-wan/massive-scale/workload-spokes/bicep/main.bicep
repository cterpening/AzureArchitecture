@minLength(3)
@maxLength(11)
param name string = 'largewan'
@minLength(2)
@maxLength(2)
param regions string[]
@minValue(1)
@maxValue(495)
param spokesPerHub int = 2
param tags object = {}
var resourceTags = union({Environment:'dev',Workload:'massive-scale-workloads',ManagedBy:'Bicep',Owner:'platform-team',CostCenter:'unassigned',DataClassification:'Internal'},tags)
resource log 'Microsoft.OperationalInsights/workspaces@2023-09-01'={
  name:'log-${name}-workloads'
  location:regions[0]
  tags:resourceTags
  properties:{sku:{name:'PerGB2018'},retentionInDays:30}
}
resource reader 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31'={
  name:'id-${name}-spoke-observer'
  location:regions[0]
  tags:resourceTags
}
resource access 'Microsoft.Authorization/roleAssignments@2022-04-01'={
  name:guid(resourceGroup().id,reader.id,'monitoring-reader')
  properties:{principalType:'ServicePrincipal',principalId:reader.properties.principalId,roleDefinitionId:subscriptionResourceId('Microsoft.Authorization/roleDefinitions','43d0d8ad-25c7-4714-9337-8ba259a9fe05')}
}
module spokes './spokes.bicep' = [for i in range(0,4):{
  name:toLower(regions[0]) != toLower(regions[1]) ? 'workloads-hub${i+1}' : fail('Select two distinct regions.')
  params:{name:name,index:i,location:regions[i / 2],start:0,count:min(spokesPerHub,250),tags:resourceTags,workspaceId:log.id}
}]
module expansion './spokes.bicep' = [for i in range(0,4):if (spokesPerHub>250) {
  name:'workloads-hub${i+1}-expansion'
  params:{name:name,index:i,location:regions[i / 2],start:250,count:max(spokesPerHub-250,0),tags:resourceTags,workspaceId:log.id}
}]
output spokeIds array=[for i in range(0,4):concat(spokes[i].outputs.ids,spokesPerHub>250 ? expansion[i]!.outputs.ids : [])]
output monitoringIdentityId string=reader.id
