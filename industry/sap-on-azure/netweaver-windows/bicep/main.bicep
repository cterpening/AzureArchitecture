import { imageVersion } from '../../bicep/modules/gallery-image.bicep'

type VmProfile = {
  image_id: string
  size: string
}
type Placement = {
  app_subnet_id: string
  db_subnet_id: string
  ascs_ip: string
  ers_ip: string
  sql_ip: string
  zones: string[]
}
@minLength(1)
@maxLength(7)
param prefix string
param location string = resourceGroup().location
param layout Placement
param profiles { central: VmProfile, app: VmProfile, sql: VmProfile }
param adminUsername string
@secure()
param adminPassword string
param logAnalyticsWorkspaceId string
param sqlDiskGiB { data: int, log: int }
param tags object = {}

var resourceTags = union({ Environment: 'Production', Workload: 'SAP-NetWeaver', ManagedBy: 'Bicep', Owner: 'SAPBasis', CostCenter: 'ERP', DataClassification: 'Confidential' }, tags)
var selected = length(layout.zones) == 2 && length(union(layout.zones, layout.zones)) == 2 && length(intersection(layout.zones, ['1', '2', '3'])) == 2 && toLower(layout.app_subnet_id) != toLower(layout.db_subnet_id) && length(union([layout.ascs_ip, layout.ers_ip], [layout.sql_ip])) == 3 ? layout.zones : fail('Use distinct subnets, two different AZs and three listener IPs.')
var tiers = ['central', 'app', 'sql']
var nodes = flatten(map(tiers, tier => map(range(0, 2), i => { name: '${prefix}-${tier}${i+1}', tier: tier, zone: selected[i] })))
var pools = ['central', 'sql']
var definitions = {
  central: [
    { name: 'ascs', ip: layout.ascs_ip, probe: 62000, service: 0, protocol: 'All' }
    { name: 'ers', ip: layout.ers_ip, probe: 62001, service: 0, protocol: 'All' }
  ]
  sql: [
    { name: 'sql', ip: layout.sql_ip, probe: 59999, service: 1433, protocol: 'Tcp' }
  ]
}
resource lbs 'Microsoft.Network/loadBalancers@2024-05-01' = [for tier in pools: {
  name: '${prefix}-${tier}-lb'
  location: location
  sku: { name: 'Standard' }
  tags: resourceTags
  properties: {
    frontendIPConfigurations: [for l in definitions[tier]: {
      name: l.name
      zones: ['1', '2', '3']
      properties: { subnet: { id: tier == 'central' ? layout.app_subnet_id : layout.db_subnet_id }, privateIPAddress: l.ip, privateIPAllocationMethod: 'Static' }
    }]
    backendAddressPools: [{ name: tier }]
    probes: [for l in definitions[tier]: { name: l.name, properties: { protocol: 'Tcp', port: l.probe } }]
    loadBalancingRules: [for l in definitions[tier]: {
      name: l.name
      properties: {
        protocol: l.protocol
        frontendPort: l.service
        backendPort: l.service
        enableFloatingIP: true
        disableOutboundSnat: true
        frontendIPConfiguration: { id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', '${prefix}-${tier}-lb', l.name) }
        probe: { id: resourceId('Microsoft.Network/loadBalancers/probes', '${prefix}-${tier}-lb', l.name) }
        backendAddressPool: { id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', '${prefix}-${tier}-lb', tier) }
      }
    }]
  }
}]
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for (tier, i) in pools: {
  name: 'availability'
  scope: lbs[i]
  properties: { workspaceId: logAnalyticsWorkspaceId, metrics: [{ category: 'AllMetrics', enabled: true }] }
}]
resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [for n in nodes: {
  name: '${n.name}-nic'
  location: location
  tags: resourceTags
  properties: {
    ipConfigurations: [{
      name: 'private'
      properties: {
        subnet: { id: n.tier == 'sql' ? layout.db_subnet_id : layout.app_subnet_id }
        privateIPAllocationMethod: 'Dynamic'
        ...(n.tier == 'app' ? {} : { loadBalancerBackendAddressPools: [{ id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', '${prefix}-${n.tier}-lb', n.tier) }] })
      }
    }]
  }
  dependsOn: [lbs]
}]
var diskTypes = ['data', 'log']
resource hosts 'Microsoft.Compute/virtualMachines@2024-11-01' = [for (n, i) in nodes: {
  name: n.name
  location: location
  zones: [n.zone]
  identity: { type: 'SystemAssigned' }
  tags: union(resourceTags, { SAPRole: n.tier })
  properties: {
    hardwareProfile: { vmSize: profiles[n.tier].size }
    osProfile: { computerName: n.name, adminUsername: adminUsername, adminPassword: adminPassword, windowsConfiguration: { provisionVMAgent: true } }
    storageProfile: {
      imageReference: { id: imageVersion(profiles[n.tier].image_id) }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
      dataDisks: n.tier == 'sql' ? map(diskTypes, (kind, lun) => {
        name: '${n.name}-${kind}'
        lun: lun
        createOption: 'Empty'
        diskSizeGB: sqlDiskGiB[kind] >= 4 && sqlDiskGiB[kind] <= 32767 ? sqlDiskGiB[kind] : fail('Supply supported SQL disk capacities.')
        caching: kind == 'data' ? 'ReadOnly' : 'None'
        managedDisk: { storageAccountType: 'Premium_LRS' }
      }) : []
    }
    networkProfile: { networkInterfaces: [{ id: nics[i].id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}]
output hostsByTier object = toObject(nodes, n => n.name, n => n.tier)
output listeners object = { ascs: layout.ascs_ip, ers: layout.ers_ip, sql: layout.sql_ip }
