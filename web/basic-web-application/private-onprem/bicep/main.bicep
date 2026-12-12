@minLength(5)
@maxLength(15)
param name string
param location string = resourceGroup().location
param hub {
  resourceGroup: string
  vnetName: string
  firewallIp: string
  firewallPolicyId: string
  resolverIp: string
  ruleGroupPriority: int
}
param onpremCidr string
param sqlAdmin {login: string, objectId: string}
param existingZoneGroup string?
param tags object = {}
var supported = onpremCidr != '0.0.0.0/0' && hub.resolverIp != hub.firewallIp && hub.ruleGroupPriority >= 100 && hub.ruleGroupPriority <= 65000
var resourceTags = union({
  Environment: 'dev'
  Workload: 'private-multitenant-web'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
},tags)
var networks = [{name: 'app',cidr: '10.90.0.0/24'}, {name: 'endpoints',cidr: '10.91.0.0/24'}]
var endpoints = [{name:'data',cidr:'10.91.0.0/25',source:'${hub.firewallIp}/32',ports:['443','1433']},{name:'ingress',cidr:'10.91.0.128/26',source:onpremCidr,ports:['443']}]
var integrationRange = '10.90.0.0/26'
resource hubNet 'Microsoft.Network/virtualNetworks@2024-05-01' existing = {name:hub.vnetName,scope:resourceGroup(hub.resourceGroup)}
resource vnets 'Microsoft.Network/virtualNetworks@2024-05-01' = [for v in networks: {
  name: supported ? 'vnet-${name}-${v.name}' : fail('Use an on-premises prefix, separate resolver/firewall addresses and an available firewall policy priority.')
  location:location
  tags:resourceTags
  properties:{addressSpace:{addressPrefixes:[v.cidr]}}
}]
module transit './hub-peerings.bicep' = {
  scope:resourceGroup(hub.resourceGroup)
  name:'transit-${name}'
  params:{hubName:hub.vnetName,spokes:[for (v,i) in networks:{name:vnets[i].name,id:vnets[i].id}]}
}
resource remote 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = [for (v,i) in networks: {
  parent:vnets[i]
  name:'to-hub'
  properties:{remoteVirtualNetwork:{id:hubNet.id},allowVirtualNetworkAccess:true,allowForwardedTraffic:true,useRemoteGateways:true}
  dependsOn:[transit]
}]
resource rt 'Microsoft.Network/routeTables@2024-05-01' = {
  name:'rt-${name}-private-data'
  location:location
  tags:resourceTags
  properties:{disableBgpRoutePropagation:false,routes:[{name:'inspect-private-data',properties:{addressPrefix:endpoints[0].cidr,nextHopType:'VirtualAppliance',nextHopIpAddress:hub.firewallIp}}]}
}
resource integration 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent:vnets[0]
  name:'app-integration'
  properties:{addressPrefix:integrationRange,routeTable:{id:rt.id},delegations:[{name:'appservice',properties:{serviceName:'Microsoft.Web/serverFarms'}}]}
}
resource nsgs 'Microsoft.Network/networkSecurityGroups@2024-05-01' = [for ep in endpoints:{
  name:'nsg-${name}-${ep.name}'
  location:location
  tags:resourceTags
  properties:{securityRules:[
    {name:'allow-authorized-source',properties:{priority:100,direction:'Inbound',access:'Allow',protocol:'Tcp',sourceAddressPrefix:ep.source,sourcePortRange:'*',destinationAddressPrefix:ep.cidr,destinationPortRanges:ep.ports}}
    {name:'deny-other-inbound',properties:{priority:200,direction:'Inbound',access:'Deny',protocol:'*',sourceAddressPrefix:'*',sourcePortRange:'*',destinationAddressPrefix:'*',destinationPortRange:'*'}}
  ]}
}]
@batchSize(1)
resource privateSubnets 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = [for (ep,i) in endpoints:{
  parent:vnets[1]
  name:'pe-${ep.name}'
  properties:{addressPrefix:ep.cidr,privateEndpointNetworkPolicies:'Enabled',networkSecurityGroup:{id:nsgs[i].id}}
}]
resource log 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name:'log-${name}-private'
  location:location
  tags:resourceTags
  properties:{sku:{name:'PerGB2018'},retentionInDays:30}
}
resource plan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name:'plan-${name}'
  location:location
  tags:resourceTags
  kind:'linux'
  sku:{name:'P1v3',tier:'PremiumV3'}
  properties:{reserved:true}
}
resource storage 'Microsoft.Storage/storageAccounts@2024-01-01' = {
  name:'st${name}private'
  location:location
  tags:resourceTags
  kind:'StorageV2'
  sku:{name:'Standard_LRS'}
  properties:{minimumTlsVersion:'TLS1_2',supportsHttpsTrafficOnly:true,allowBlobPublicAccess:false,allowSharedKeyAccess:false,publicNetworkAccess:'Disabled'}
}
resource vault 'Microsoft.KeyVault/vaults@2024-11-01' = {
  name:'kv-${name}-pv'
  location:location
  tags:resourceTags
  properties:{tenantId:tenant().tenantId,sku:{name:'standard',family:'A'},enableRbacAuthorization:true,publicNetworkAccess:'Disabled',enablePurgeProtection:true,accessPolicies:[]}
}
resource app 'Microsoft.Web/sites@2024-11-01' = {
  name:'app-${name}'
  location:location
  tags:resourceTags
  kind:'app,linux'
  identity:{type:'SystemAssigned'}
  properties:{
    serverFarmId:plan.id
    httpsOnly:true
    publicNetworkAccess:'Disabled'
    virtualNetworkSubnetId:integration.id
    siteConfig:{
      vnetRouteAllEnabled:true
      alwaysOn:true
      ftpsState:'Disabled'
      minTlsVersion:'1.2'
      linuxFxVersion:'NODE|24-lts'
      appCommandLine:'printf \'%s\' "$APP_SOURCE_B64" | base64 -d >/tmp/private-app.cjs && exec node /tmp/private-app.cjs'
      appSettings:[
        {name:'APP_SOURCE_B64',value:loadFileAsBase64('../app.cjs')}
        {name:'WEBSITE_DNS_SERVER',value:'168.63.129.16'}
        {name:'BLOB_HOST',value:split(storage.properties.primaryEndpoints.blob,'/')[2]}
        {name:'VAULT_HOST',value:split(vault.properties.vaultUri,'/')[2]}
      ]
    }
  }
}
resource publishing 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = [for channel in ['ftp','scm']:{
  parent:app
  name:channel
  properties:{allow:false}
}]
resource server 'Microsoft.Sql/servers@2023-08-01' = {
  name:'sql-${name}'
  location:location
  tags:resourceTags
  properties:{version:'12.0',publicNetworkAccess:'Disabled',minimalTlsVersion:'1.2',administrators:{administratorType:'ActiveDirectory',principalType:'Group',login:sqlAdmin.login,sid:sqlAdmin.objectId,tenantId:tenant().tenantId,azureADOnlyAuthentication:true}}
}
resource sqlProxy 'Microsoft.Sql/servers/connectionPolicies@2023-08-01' = {parent:server,name:'default',properties:{connectionType:'Proxy'}}
resource database 'Microsoft.Sql/servers/databases@2023-08-01' = {parent:server,name:'application',location:location,tags:resourceTags,sku:{name:'Basic',tier:'Basic'}}
var targets=[
  {key:'app',id:app.id,group:'sites',zone:'privatelink.azurewebsites.net',subnet:1}
  {key:'sql',id:server.id,group:'sqlServer',zone:'privatelink.database.windows.net',subnet:0}
  {key:'blob',id:storage.id,group:'blob',zone:'privatelink.blob.core.windows.net',subnet:0}
  {key:'vault',id:vault.id,group:'vault',zone:'privatelink.vaultcore.azure.net',subnet:0}
]
module dns './zones.bicep' = {
  scope:resourceGroup(existingZoneGroup ?? resourceGroup().name)
  name:'private-dns-${name}'
  params:{name:name,zones:[for t in targets:t.zone],existing:existingZoneGroup != null,hubId:hubNet.id,appId:vnets[0].id,endpointId:vnets[1].id,tags:resourceTags}
}
resource pe 'Microsoft.Network/privateEndpoints@2024-05-01' = [for t in targets:{
  name:'pe-${name}-${t.key}'
  location:location
  tags:resourceTags
  properties:{subnet:{id:privateSubnets[t.subnet].id},privateLinkServiceConnections:[{name:t.key,properties:{privateLinkServiceId:t.id,groupIds:[t.group]}}]}
}]
resource records 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = [for (t,i) in targets:{
  parent:pe[i]
  name:'private'
  properties:{privateDnsZoneConfigs:[{name:'zone',properties:{privateDnsZoneId:dns.outputs.zoneIds[i]}}]}
}]
var policyParts = split(hub.firewallPolicyId,'/')
module rules './firewall-rules.bicep' = {
  scope:resourceGroup(policyParts[4])
  name:'inspected-data-${name}'
  params:{
    name:name
    policyName:last(policyParts)
    priority:hub.ruleGroupPriority
    source:integrationRange
    blobHost:split(storage.properties.primaryEndpoints.blob,'/')[2]
    vaultHost:split(vault.properties.vaultUri,'/')[2]
    sqlHost:server.properties.fullyQualifiedDomainName
  }
}
resource blobRead 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope:storage
  name:guid(storage.id,app.id,'read-blobs')
  properties:{roleDefinitionId:subscriptionResourceId('Microsoft.Authorization/roleDefinitions','2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'),principalId:app.identity.principalId,principalType:'ServicePrincipal'}
}
resource vaultRead 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope:vault
  name:guid(vault.id,app.id,'read-metadata')
  properties:{roleDefinitionId:subscriptionResourceId('Microsoft.Authorization/roleDefinitions','21090545-7ca7-4776-b22c-e363652d74d2'),principalId:app.identity.principalId,principalType:'ServicePrincipal'}
}
resource diag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {scope:app,name:'private-web',properties:{workspaceId:log.id,logs:[{category:'AppServiceHTTPLogs',enabled:true}]}}
output webHost string = app.properties.defaultHostName
output scmHost string = 'app-${name}.scm.azurewebsites.net'
output forwarding object = {zone:'azurewebsites.net',resolver:hub.resolverIp}
