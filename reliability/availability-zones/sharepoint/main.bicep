@minLength(1)
@maxLength(9)
param prefix string
param location string = resourceGroup().location
param webSubnetId string
param appSubnetId string
param frontendIp string
@minLength(2)
@maxLength(2)
param zones string[] = ['1', '2']
param adminUsername string
@secure()
param adminPassword string
param logAnalyticsWorkspaceId string
param tags object = {}

var resourceTags = union({ Environment: 'Production', Workload: 'SharePoint', ManagedBy: 'Bicep', Owner: 'Collaboration', CostCenter: 'IT', DataClassification: 'Internal' }, tags)
var nodes = [
  { key: 'web1', web: true, slot: 0, role: 'WebFrontEndWithDistributedCache' }
  { key: 'web2', web: true, slot: 1, role: 'WebFrontEndWithDistributedCache' }
  { key: 'app1', web: false, slot: 0, role: 'ApplicationWithSearch' }
  { key: 'app2', web: false, slot: 1, role: 'ApplicationWithSearch' }
]
var selectedZones = length(union(zones, zones)) == 2 ? zones : fail('Use two distinct zones.')
var lbName = '${prefix}-web'
var frontend = resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', lbName, 'private')
var pool = resourceId('Microsoft.Network/loadBalancers/backendAddressPools', lbName, 'web')
var probe = resourceId('Microsoft.Network/loadBalancers/probes', lbName, 'https')
resource lb 'Microsoft.Network/loadBalancers@2024-05-01' = {
  name: lbName
  location: location
  sku: { name: 'Standard' }
  tags: resourceTags
  properties: {
    frontendIPConfigurations: [{ name: 'private', zones: ['1', '2', '3'], properties: { subnet: { id: webSubnetId }, privateIPAddress: frontendIp, privateIPAllocationMethod: 'Static' } }]
    backendAddressPools: [{ name: 'web' }]
    probes: [{ name: 'https', properties: { protocol: 'Tcp', port: 443, intervalInSeconds: 15, numberOfProbes: 2 } }]
    loadBalancingRules: [{
      name: 'https'
      properties: {
        frontendIPConfiguration: { id: frontend }
        backendAddressPool: { id: pool }
        probe: { id: probe }
        protocol: 'Tcp'
        frontendPort: 443
        backendPort: 443
        disableOutboundSnat: true
      }
    }]
  }
}
resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [for node in nodes: {
  name: '${prefix}-${node.key}-nic'
  location: location
  tags: resourceTags
  properties: {
    ipConfigurations: [{
      name: 'private'
      properties: {
        subnet: { id: node.web ? webSubnetId : appSubnetId }
        privateIPAllocationMethod: 'Dynamic'
        ...(node.web ? { loadBalancerBackendAddressPools: [{ id: pool }] } : {})
      }
    }]
  }
  dependsOn: [lb]
}]
resource hosts 'Microsoft.Compute/virtualMachines@2024-11-01' = [for (node, i) in nodes: {
  name: '${prefix}-${node.key}'
  location: location
  zones: [selectedZones[node.slot]]
  identity: { type: 'SystemAssigned' }
  tags: union(resourceTags, { SharePointMinRole: node.role })
  properties: {
    hardwareProfile: { vmSize: 'Standard_D8s_v5' }
    osProfile: {
      adminUsername: adminUsername
      adminPassword: adminPassword
      computerName: '${prefix}-${node.key}'
      windowsConfiguration: { provisionVMAgent: true, enableAutomaticUpdates: true }
    }
    storageProfile: {
      imageReference: { publisher: 'MicrosoftWindowsServer', offer: 'WindowsServer', sku: '2022-datacenter-g2', version: 'latest' }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
    }
    networkProfile: { networkInterfaces: [{ id: nics[i].id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}]
resource diagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'sharepoint-web'
  scope: lb
  properties: { workspaceId: logAnalyticsWorkspaceId, metrics: [{ category: 'AllMetrics', enabled: true }] }
}
output hostRoles object = toObject(nodes, n => '${prefix}-${n.key}', n => n.role)
output privateSiteIp string = frontendIp
