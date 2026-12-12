@minLength(4)
@maxLength(20)
param name string='edgeaks'
param location string=resourceGroup().location
param site {customLocationId:string,logicalNetworkId:string,subnet:string}
param kubernetesVersion string
param adminGroupObjectId string
param runtimePrincipalId string
param sshPublicKey string
@allowed([3,5])
param controlPlanes int=3
@minValue(3)
param workerCount int=3
param gitSource {url:string,commit:string,path:string}
param tags object={}
var resourceTags=union({Environment:'dev',Workload:'azure-local-aks',ManagedBy:'Bicep',Owner:'platform-team',CostCenter:'unassigned',DataClassification:'Internal'},tags)
var octets=split(split(site.subnet,'/')[0],'.')
var lanAllowed=endsWith(site.subnet,'/24') && !(octets[0]=='10' && (octets[1]=='244' || (int(octets[1])>=96 && int(octets[1])<=111)))
var valid=lanAllowed && startsWith(gitSource.url,'https://') && length(gitSource.commit)==40 && startsWith(gitSource.path,'./') && contains(toLower(site.customLocationId),'/providers/microsoft.extendedlocation/customlocations/') && contains(toLower(site.logicalNetworkId),'/providers/microsoft.azurestackhci/logicalnetworks/')
var controlVip=cidrHost(site.subnet,7)
var serviceRange='${cidrHost(site.subnet,192)}-${cidrHost(site.subnet,221)}'
resource cluster 'Microsoft.Kubernetes/connectedClusters@2024-01-01'={
  name:valid ? name : fail('Provide the Azure Local logical network, custom location, separated /24 LAN and immutable Git source.')
  location:location
  tags:resourceTags
  kind:'ProvisionedCluster'
  identity:{type:'SystemAssigned'}
  properties:{agentPublicKeyCertificate:'',aadProfile:{enableAzureRBAC:true}}
}
resource provisioned 'Microsoft.HybridContainerService/provisionedClusterInstances@2024-01-01'={
  scope:cluster
  name:'default'
  extendedLocation:{type:'CustomLocation',name:site.customLocationId}
  properties:{
    kubernetesVersion:kubernetesVersion
    linuxProfile:{ssh:{publicKeys:[{keyData:sshPublicKey}]}}
    controlPlane:{count:controlPlanes,vmSize:'Standard_A4_v2',controlPlaneEndpoint:{hostIP:controlVip}}
    agentPoolProfiles:[{name:'workers',count:workerCount,osType:'Linux',vmSize:'Standard_A4_v2'}]
    cloudProviderProfile:{infraNetworkProfile:{vnetSubnetIds:[site.logicalNetworkId]}}
    networkProfile:{networkPolicy:'calico',podCidr:'10.244.0.0/16',loadBalancerProfile:{count:0}}
    storageProfile:{nfsCsiDriver:{enabled:false},smbCsiDriver:{enabled:false}}
  }
}
resource operators 'Microsoft.Authorization/roleAssignments@2022-04-01'=[for id in ['8393591c-06b9-48a2-a542-1bd6b377f6a2','00493d72-78f6-4148-b6c5-d3ce8e4799dd']:{
  name:guid(cluster.id,adminGroupObjectId,id)
  scope:cluster
  properties:{roleDefinitionId:subscriptionResourceId('Microsoft.Authorization/roleDefinitions',id),principalType:'Group',principalId:adminGroupObjectId}
}]
resource log 'Microsoft.OperationalInsights/workspaces@2023-09-01'={
  name:'log-${name}-local'
  location:location
  tags:resourceTags
  properties:{sku:{name:'PerGB2018'},retentionInDays:30}
}
resource diagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview'={
  name:'control-plane'
  scope:cluster
  properties:{workspaceId:log.id,logAnalyticsDestinationType:'Dedicated',logs:[{category:'kube-apiserver',enabled:true},{category:'kube-audit-admin',enabled:true}]}
  dependsOn:[provisioned]
}
var extensions=[
  {name:'arcnetworking',type:'microsoft.arcnetworking',settings:{k8sRuntimeFpaObjectId:runtimePrincipalId}}
  {name:'azuremonitor-containers',type:'Microsoft.AzureMonitor.Containers',settings:{logAnalyticsWorkspaceResourceID:log.id}}
  {name:'azurepolicy',type:'Microsoft.PolicyInsights',settings:{}}
  {name:'flux',type:'microsoft.flux',settings:{}}
]
resource addons 'Microsoft.KubernetesConfiguration/extensions@2023-05-01'=[for x in extensions:{
  name:x.name
  scope:cluster
  identity:{type:'SystemAssigned'}
  properties:{extensionType:x.type,releaseTrain:'Stable',autoUpgradeMinorVersion:true,configurationSettings:x.settings}
  dependsOn:[provisioned]
}]
resource addresses 'Microsoft.KubernetesRuntime/loadBalancers@2024-03-01'={
  scope:cluster
  name:'applications'
  properties:{addresses:[serviceRange],advertiseMode:'ARP',serviceSelector:{'app.kubernetes.io/part-of':'azure-local-baseline'}}
  dependsOn:[addons[0]]
}
resource unprivileged 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name:'baseline-no-privileged'
  scope:cluster
  properties:{
    policyDefinitionId:tenantResourceId('Microsoft.Authorization/policyDefinitions','95edb821-ddaf-4404-9732-666045e056b4')
    parameters:{effect:{value:'Deny'},namespaces:{value:['local-baseline']}}
  }
  dependsOn:[addons[2]]
}
resource sync 'Microsoft.KubernetesConfiguration/fluxConfigurations@2023-05-01'={
  name:'local-baseline'
  scope:cluster
  properties:{
    namespace:'flux-system'
    scope:'cluster'
    sourceKind:'GitRepository'
    gitRepository:{url:gitSource.url,repositoryRef:{commit:gitSource.commit},syncIntervalInSeconds:300,timeoutInSeconds:120}
    kustomizations:{applications:{path:gitSource.path,wait:true,prune:true,timeoutInSeconds:300,syncIntervalInSeconds:300,retryIntervalInSeconds:60}}
  }
  dependsOn:[addons[3],addresses]
}
output controlPlaneVip string=controlVip
output loadBalancerRange string=serviceRange
output clusterId string=cluster.id
