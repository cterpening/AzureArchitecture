@minLength(3)
@maxLength(16)
param name string = 'deptwan'
param location string = 'eastus2'
param sshPublicKey string
param adminUsername string = 'azureuser'
@description('Existing, provisioned ExpressRoute AzurePrivatePeering ID in the same subscription.')
param branchPeeringId string = ''
param tags object = {}
var topology = loadJsonContent('../topology.json')
var nets = items(topology.networks)
var keys = map(nets, x => x.key)
var nvas = filter(nets, x => contains(x.value, 'appliance'))
var nvaKeys = map(nvas, x => x.key)
var workloads = filter(nets, x => !contains(x.value, 'appliance'))
var direct = filter(nets, x => x.value.department == 'it')
var pairs = flatten(map(workloads, x => [
  { from: x.key, to: '${x.value.department}Transit', name: '${x.key}-to-inspection' }
  { from: '${x.value.department}Transit', to: x.key, name: 'inspection-to-${x.key}' }
]))
var resourceTags = union({
  Environment: 'dev'
  Workload: 'department-routing'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var branchEnabled = empty(branchPeeringId) ? false : ((contains(toLower(branchPeeringId), '/providers/microsoft.network/expressroutecircuits/') && endsWith(toLower(branchPeeringId), '/peerings/azureprivatepeering') && length(split(branchPeeringId, '/')) == 11) ? true : fail('Use a full ExpressRoute private peering resource ID.'))

resource wan 'Microsoft.Network/virtualWans@2024-05-01' = {
  name: 'wan-${name}'
  location: location
  tags: resourceTags
  properties: { type: 'Standard' }
}
resource hub 'Microsoft.Network/virtualHubs@2024-05-01' = {
  name: 'hub-${name}'
  location: location
  tags: resourceTags
  properties: { virtualWan: { id: wan.id }, addressPrefix: topology.hub, sku: 'Standard' }
}
var defaultTableId = '${hub.id}/hubRouteTables/defaultRouteTable'
resource pips 'Microsoft.Network/publicIPAddresses@2024-05-01' = [for n in nvas: {
  name: 'pip-${name}-${n.key}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}]
resource nat 'Microsoft.Network/natGateways@2024-05-01' = [for (n, i) in nvas: {
  name: 'nat-${name}-${n.key}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: pips[i].id }] }
}]
resource udrs 'Microsoft.Network/routeTables@2024-05-01' = [for n in workloads: {
  name: 'udr-${n.key}'
  location: location
  tags: resourceTags
  properties: {
    disableBgpRoutePropagation: n.value.department == 'ot'
    routes: [for prefix in (n.value.department == 'it' ? ['0.0.0.0/0', topology.performanceAggregate] : ['0.0.0.0/0', '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16']): {
      name: prefix == '0.0.0.0/0' ? 'default-via-inspection' : 'inspect-${replace(replace(prefix, '.', '-'), '/', '-')}'
      properties: { addressPrefix: prefix, nextHopType: 'VirtualAppliance', nextHopIpAddress: topology.networks['${n.value.department}Transit'].appliance }
    }]
  }
}]
resource vnets 'Microsoft.Network/virtualNetworks@2024-05-01' = [for n in nets: {
  name: 'vnet-${name}-${n.key}'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: [n.value.prefix] }
    subnets: [{
      name: 'workload'
      properties: union({ addressPrefix: n.value.subnet }, contains(nvaKeys, n.key)
        ? { natGateway: { id: resourceId('Microsoft.Network/natGateways', 'nat-${name}-${n.key}') } }
        : { routeTable: { id: resourceId('Microsoft.Network/routeTables', 'udr-${n.key}') } })
    }]
  }
  dependsOn: [nat, udrs]
}]
@batchSize(1)
resource peerings 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = [for pair in pairs: {
  name: '${vnets[indexOf(keys, pair.from)].name}/${pair.name}'
  properties: {
    remoteVirtualNetwork: { id: vnets[indexOf(keys, pair.to)].id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
}]
resource secureConnection 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2024-05-01' = {
  parent: hub
  name: 'connection-otTransit'
  properties: {
    remoteVirtualNetwork: { id: vnets[indexOf(keys, 'otTransit')].id }
    enableInternetSecurity: false
    routingConfiguration: {
      associatedRouteTable: { id: defaultTableId }
      propagatedRouteTables: { ids: [{ id: defaultTableId }], labels: [] }
      vnetRoutes: {
        staticRoutes: [{ name: 'inspect-ot', addressPrefixes: [topology.secureAggregate], nextHopIpAddress: topology.networks.otTransit.appliance }]
      }
    }
  }
}
var securedRoute = { name: 'ot-via-inspection', destinationType: 'CIDR', destinations: [topology.secureAggregate], nextHopType: 'ResourceId', nextHop: secureConnection.id }
// This deployment owns a new dedicated hub, including its automatically created default table.
resource defaultTable 'Microsoft.Network/virtualHubs/hubRouteTables@2024-05-01' = {
  parent: hub
  name: 'defaultRouteTable'
  properties: { labels: ['default'], routes: [securedRoute] }
}
resource performance 'Microsoft.Network/virtualHubs/hubRouteTables@2024-05-01' = {
  parent: hub
  name: 'performance'
  properties: { labels: ['department-performance'], routes: [securedRoute] }
}
@batchSize(1)
resource itConnections 'Microsoft.Network/virtualHubs/hubVirtualNetworkConnections@2024-05-01' = [for n in direct: {
  parent: hub
  name: 'connection-${n.key}'
  properties: {
    remoteVirtualNetwork: { id: vnets[indexOf(keys, n.key)].id }
    enableInternetSecurity: false
    routingConfiguration: {
      associatedRouteTable: { id: performance.id }
      propagatedRouteTables: { ids: [{ id: defaultTable.id }], labels: [] }
    }
  }
}]
resource er 'Microsoft.Network/expressRouteGateways@2024-05-01' = if (branchEnabled) {
  name: 'er-${name}'
  location: location
  tags: resourceTags
  properties: { virtualHub: { id: hub.id }, autoScaleConfiguration: { bounds: { min: 1 } } }
}
resource branch 'Microsoft.Network/expressRouteGateways/expressRouteConnections@2024-05-01' = if (branchEnabled) {
  parent: er
  name: 'department-branch'
  properties: {
    expressRouteCircuitPeering: { id: branchPeeringId }
    enableInternetSecurity: false
    routingConfiguration: {
      associatedRouteTable: { id: defaultTable.id }
      propagatedRouteTables: { ids: [{ id: defaultTable.id }, { id: performance.id }], labels: [] }
    }
  }
}
resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [for n in nvas: {
  name: 'nic-${name}-${n.key}'
  location: location
  tags: resourceTags
  properties: {
    enableIPForwarding: true
    ipConfigurations: [{
      name: 'private'
      properties: { privateIPAllocationMethod: 'Static', privateIPAddress: n.value.appliance, subnet: { id: '${vnets[indexOf(keys, n.key)].id}/subnets/workload' } }
    }]
  }
}]
var bootstrap = loadFileAsBase64('../appliance.cloud-config')
resource appliances 'Microsoft.Compute/virtualMachines@2024-07-01' = [for (n, i) in nvas: {
  name: 'nva-${name}-${n.key}'
  location: location
  tags: resourceTags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v5' }
    osProfile: {
      computerName: 'nva-${n.key}'
      adminUsername: adminUsername
      customData: bootstrap
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: sshPublicKey }] }
      }
    }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [{ id: nics[i].id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}]
resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${name}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for (n, i) in nvas: {
  name: 'nva-forwarding'
  scope: nics[i]
  properties: { workspaceId: workspace.id, metrics: [{ category: 'AllMetrics', enabled: true }] }
}]
output workloadSubnetIds object = toObject(workloads, x => x.key, x => resourceId('Microsoft.Network/virtualNetworks/subnets', 'vnet-${name}-${x.key}', 'workload'))
output inspectionAddresses object = toObject(nvas, x => x.key, x => x.value.appliance)
