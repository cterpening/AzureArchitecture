param name string
param region object
param edge object
param azurePeers array
param identityId string
param clientId string
param adminUsername string = 'edgeadmin'
param tags object

var udpRules = [for (t,i) in edge.tunnels: {
  name: 'overlay-${t.name}'
  properties: {
    priority: 200+i
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Udp'
    sourceAddressPrefix: t.listen_from
    sourcePortRange: '*'
    destinationAddressPrefix: edge.routerIp
    destinationPortRange: string(t.listen_port)
  }
}]
// The gallery guest reads each private key from this vault using its own identity.
#disable-next-line no-hardcoded-env-urls
var validTunnels = !empty(edge.tunnels) && empty(filter(edge.tunnels, t => endsWith(t.listen_from, '/0') || !startsWith(toLower(t.secret_uri), 'https://${toLower(last(split(region.vaultId,'/')))}.vault.azure.net/secrets/') || length(split(t.secret_uri,'/')) != 5 || t.listen_port <= 0 || t.listen_port > 65535))
var rootCfg = {
  router_id: edge.routerIp
  azure_peers: azurePeers
  client_id: clientId
  edge: { asn: region.asn, standby: edge.standby, spoke_prefixes: region.spokePrefixes, remote_prefixes: region.remotePrefixes, tunnels: edge.tunnels }
}

resource underlay 'Microsoft.Network/publicIPAddresses@2023-11-01' = if (edge.?underlayIpId == null) {
  name: '${name}-udp'
  location: region.region
  zones: [edge.zone]
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
  tags: tags
}
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: validTunnels ? name : fail('Tunnel endpoints need explicit UDP sources and versionless secrets in the supplied vault.')
  location: region.region
  properties: {
    securityRules: concat([{
      name: 'azure-bgp'
      properties: { priority: 100, direction: 'Inbound', access: 'Allow', protocol: 'Tcp', sourceAddressPrefixes: azurePeers, sourcePortRange: '*', destinationAddressPrefix: edge.routerIp, destinationPortRange: '179' }
    }], udpRules, [
      { name: 'forward-spoke-traffic', properties: { priority: 500, direction: 'Inbound', access: 'Allow', protocol: '*', sourceAddressPrefixes: region.spokePrefixes, sourcePortRange: '*', destinationAddressPrefixes: region.remotePrefixes, destinationPortRange: '*' } }
      { name: 'deny-other-inbound', properties: { priority: 4000, direction: 'Inbound', access: 'Deny', protocol: '*', sourceAddressPrefix: '*', sourcePortRange: '*', destinationAddressPrefix: '*', destinationPortRange: '*' } }
    ])
  }
  tags: tags
}
resource nic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: name
  location: region.region
  properties: {
    enableIPForwarding: true
    networkSecurityGroup: { id: nsg.id }
    ipConfigurations: [{
      name: 'transit'
      properties: { primary: true, privateIPAllocationMethod: 'Static', privateIPAddress: edge.routerIp, subnet: {id:region.subnetId}, publicIPAddress: {id:edge.?underlayIpId ?? underlay!.id} }
    }]
  }
  tags: tags
}
resource vm 'Microsoft.Compute/virtualMachines@2024-11-01' = {
  name: name
  location: region.region
  zones: [edge.zone]
  identity: { type:'UserAssigned', userAssignedIdentities: { '${identityId}': {} } }
  properties: {
    hardwareProfile: { vmSize: region.vmSize }
    osProfile: {
      adminUsername: adminUsername
      computerName: name
      customData: base64(replace(loadTextContent('../guest/cloud-init.yaml'),'__PROFILE__',base64(string(rootCfg))))
      linuxConfiguration: { disablePasswordAuthentication: true, ssh: { publicKeys: [{ path:'/home/${adminUsername}/.ssh/authorized_keys', keyData:region.sshPublicKey }] } }
    }
    storageProfile: { imageReference: {id:region.galleryImageId}, osDisk: { osType:'Linux', createOption:'FromImage', caching:'ReadWrite', managedDisk: {storageAccountType:'Premium_LRS'} } }
    networkProfile: { networkInterfaces: [{id:nic.id,properties:{primary:true}}] }
    diagnosticsProfile: { bootDiagnostics: {enabled:true} }
  }
  tags: tags
}
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'edge-metrics'
  scope: vm
  properties: { workspaceId:region.workspaceId, metrics:[{category:'AllMetrics',enabled:true}] }
}
