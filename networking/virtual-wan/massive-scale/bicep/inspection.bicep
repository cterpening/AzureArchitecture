param suffix string
param location string
param aggregate string
param securityCidr string
param frontend string
param sshPublicKey string
param adminUsername string='azureops'
param workspaceId string
param tags object
resource pip 'Microsoft.Network/publicIPAddresses@2024-05-01'={
  name:'pip-${suffix}'
  location:location
  tags:tags
  sku:{name:'Standard'}
  properties:{publicIPAllocationMethod:'Static'}
}
resource nat 'Microsoft.Network/natGateways@2024-05-01'={
  name:'nat-${suffix}'
  location:location
  tags:tags
  sku:{name:'Standard'}
  properties:{publicIpAddresses:[{id:pip.id}]}
}
resource rt 'Microsoft.Network/routeTables@2024-05-01'={
  name:'rt-${suffix}'
  location:location
  tags:tags
  properties:{disableBgpRoutePropagation:false,routes:[{name:'internet',properties:{addressPrefix:'0.0.0.0/0',nextHopType:'Internet'}}]}
}
resource network 'Microsoft.Network/virtualNetworks@2024-05-01'={
  name:'security-${suffix}'
  location:location
  tags:tags
  properties:{addressSpace:{addressPrefixes:[securityCidr]},subnets:[{name:'inspection',properties:{addressPrefix:securityCidr,routeTable:{id:rt.id},natGateway:{id:nat.id}}}]}
}
var subnetId='${network.id}/subnets/inspection'
resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01'={
  name:'nsg-${suffix}'
  location:location
  tags:tags
  properties:{
    securityRules:[
      {name:'platform-health',properties:{priority:100,direction:'Inbound',access:'Allow',protocol:'Tcp',sourceAddressPrefix:'AzureLoadBalancer',sourcePortRange:'*',destinationAddressPrefix:'*',destinationPortRange:'8080'}}
      {name:'inspect-routed-https',properties:{priority:110,direction:'Inbound',access:'Allow',protocol:'Tcp',sourceAddressPrefixes:[aggregate,'172.16.0.0/16'],sourcePortRange:'*',destinationAddressPrefix:'*',destinationPortRange:'443'}}
      {name:'deny-other-inbound',properties:{priority:200,direction:'Inbound',access:'Deny',protocol:'*',sourceAddressPrefix:'*',sourcePortRange:'*',destinationAddressPrefix:'*',destinationPortRange:'*'}}
    ]
  }
}
var ilbName='ilb-${suffix}'
var lbId=resourceId('Microsoft.Network/loadBalancers',ilbName)
var backendId='${lbId}/backendAddressPools/inspectors'
resource lb 'Microsoft.Network/loadBalancers@2024-05-01'={
  name:ilbName
  location:location
  tags:tags
  sku:{name:'Standard'}
  properties:{
    frontendIPConfigurations:[{name:'inspection',zones:['1','2','3'],properties:{subnet:{id:subnetId},privateIPAllocationMethod:'Static',privateIPAddress:frontend}}]
    backendAddressPools:[{name:'inspectors',properties:{}}]
    probes:[{name:'policy-ready',properties:{protocol:'Http',port:8080,requestPath:'/ready',intervalInSeconds:5,numberOfProbes:2}}]
    loadBalancingRules:[{
      name:'ha-ports'
      properties:{
        frontendIPConfiguration:{id:'${lbId}/frontendIPConfigurations/inspection'}
        backendAddressPool:{id:backendId}
        probe:{id:'${lbId}/probes/policy-ready'}
        frontendPort:0
        backendPort:0
        protocol:'All'
        enableFloatingIP:true
        disableOutboundSnat:true
      }
    }]
  }
}
var policySource=replace(loadTextContent('../inspection.nft'),'\r\n','\n')
var bootstrapSource=replace(loadTextContent('../appliance.cloud-config'),'\r\n','\n')
var config=base64(replace(bootstrapSource,'__POLICY_BASE64__',base64(replace(policySource,'__WORKLOAD__',aggregate))))
resource pool 'Microsoft.Compute/virtualMachineScaleSets@2024-07-01'={
  name:'nva-${suffix}'
  location:location
  tags:tags
  zones:['1','2']
  identity:{type:'SystemAssigned'}
  sku:{name:'Standard_D4s_v5',tier:'Standard',capacity:2}
  properties:{
    orchestrationMode:'Uniform'
    overprovision:true
    zoneBalance:true
    upgradePolicy:{mode:'Manual'}
    virtualMachineProfile:{
      osProfile:{
        computerNamePrefix:'nva'
        adminUsername:adminUsername
        customData:config
        linuxConfiguration:{disablePasswordAuthentication:true,ssh:{publicKeys:[{path:'/home/${adminUsername}/.ssh/authorized_keys',keyData:sshPublicKey}]}}
      }
      storageProfile:{
        imageReference:{publisher:'Canonical',offer:'ubuntu-24_04-lts',sku:'server',version:'latest'}
        osDisk:{createOption:'FromImage',caching:'ReadWrite',managedDisk:{storageAccountType:'StandardSSD_LRS'}}
      }
      networkProfile:{networkInterfaceConfigurations:[{
        name:'forwarding'
        properties:{
          primary:true
          enableIPForwarding:true
          enableAcceleratedNetworking:true
          networkSecurityGroup:{id:nsg.id}
          ipConfigurations:[{name:'private',properties:{primary:true,subnet:{id:subnetId},loadBalancerBackendAddressPools:[{id:backendId}]}}]
        }
      }]}
      diagnosticsProfile:{bootDiagnostics:{enabled:true}}
    }
  }
  dependsOn:[lb]
}
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview'={
  name:'inspection-lb-metrics'
  scope:lb
  properties:{workspaceId:workspaceId,metrics:[{category:'AllMetrics',enabled:true}]}
}
output securityVnetId string=network.id
