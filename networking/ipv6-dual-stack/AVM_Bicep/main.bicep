targetScope = 'resourceGroup'

@minLength(2)
@maxLength(16)
@description('Short lowercase workload name. Use letters and digits, starting with a letter.')
param projectName string = 'dualstack'

@allowed(['dev', 'test', 'prod'])
param environment string = 'dev'
param location string = 'eastus'

@description('Dedicated, network-aligned IPv4 /16 aggregate.')
param ipv4Cidr string = '10.42.0.0/16'

@description('Dedicated, network-aligned IPv6 /48 aggregate.')
param ipv6Cidr string = 'fd42:617a:7572::/48'

param enableMonitoring bool = true

@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('An OpenSSH RSA public key of at least 2048 bits creates two private lab VMs. Empty disables both.')
param probeSshPublicKey string = ''

@minLength(1)
@maxLength(32)
param probeAdminUsername string = 'azureuser'
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var prefix = '${projectName}-${environment}'
var resourceTags = union(
  {
    Workload: projectName
    Environment: environment
    ManagedBy: 'Bicep'
    Owner: 'NetworkPlatform'
    CostCenter: 'Networking'
    DataClassification: 'Internal'
  },
  tags
)
var ipv4 = endsWith(ipv4Cidr, '/16') && contains(ipv4Cidr, '.') && parseCidr(ipv4Cidr).network == first(split(
    ipv4Cidr,
    '/'
  ))
  ? ipv4Cidr
  : fail('Supply a network-aligned IPv4 /16.')
var ipv6 = endsWith(ipv6Cidr, '/48') && contains(ipv6Cidr, ':') && parseCidr(ipv6Cidr).network == parseCidr('${first(split(ipv6Cidr, '/'))}/128').network
  ? ipv6Cidr
  : fail('Supply a network-aligned IPv6 /48.')
var probeKey = trim(probeSshPublicKey)
var withProbes = empty(probeKey)
  ? false
  : startsWith(probeKey, 'ssh-rsa ') ? true : fail('Supply an OpenSSH RSA public key.')
var roles = ['hub', 'spoke']
var networks = [
  for i in range(0, 2): {
    name: 'vnet-${prefix}-${roles[i]}'
    ipv4: cidrSubnet(ipv4, 20, i)
    ipv6: cidrSubnet(ipv6, 56, i)
  }
]
var subnets = [
  for network in networks: {
    ipv4: cidrSubnet(network.ipv4, 24, 0)
    ipv6: cidrSubnet(network.ipv6, 64, 0)
  }
]
var probes = [
  for subnet in subnets: {
    // ARM indexes the first usable address at zero in both families.
    ipv4: cidrHost(subnet.ipv4, 9)
    ipv6: cidrHost(subnet.ipv6, 9)
  }
]
var probeScript = loadTextContent('../bicep/../probe.py')
var families = ['ipv4', 'ipv6']

func allowPeerSsh(family string, priority int, source string, destination string) object => {
  name: 'allow-peer-ssh-${family}'
  properties: {
    priority: priority
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourceAddressPrefix: source
    destinationAddressPrefix: destination
    sourcePortRange: '*'
    destinationPortRange: '22'
  }
}

resource securityGroups 'Microsoft.Network/networkSecurityGroups@2024-05-01' = [
  for (role, i) in roles: {
    name: 'nsg-${prefix}-${role}'
    location: location
    tags: resourceTags
    properties: {
      securityRules: [
        allowPeerSsh('ipv4', 100, subnets[1 - i].ipv4, subnets[i].ipv4)
        allowPeerSsh('ipv6', 110, subnets[1 - i].ipv6, subnets[i].ipv6)
        {
          name: 'deny-other-inbound'
          properties: {
            priority: 4000
            direction: 'Inbound'
            access: 'Deny'
            protocol: '*'
            sourceAddressPrefix: '*'
            destinationAddressPrefix: '*'
            sourcePortRange: '*'
            destinationPortRange: '*'
          }
        }
      ]
    }
  }
]

module vnetsAvm 'br/public:avm/res/network/virtual-network:0.10.2' = [
  for (network, i) in networks: {
    name: 'avm-${uniqueString(deployment().name, network.name, 'vnets')}'
    params: {
      addressPrefixes: [network.ipv4, network.ipv6]
      subnets: [
        {
          name: 'snet-workload'
          addressPrefixes: [subnets[i].ipv4, subnets[i].ipv6]
          defaultOutboundAccess: false
          networkSecurityGroupResourceId: securityGroups[i].id
        }
      ]
      name: network.name
      location: location
      tags: resourceTags
      enableTelemetry: enableAvmTelemetry
    }
  }
]

resource vnets 'Microsoft.Network/virtualNetworks@2024-05-01' existing = [
  for (network, i) in networks: {
    name: network.name
  }
]

var peerAccess = {
  allowVirtualNetworkAccess: true
  allowForwardedTraffic: false
  allowGatewayTransit: false
  useRemoteGateways: false
}
resource hubToSpoke 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: vnets[0]
  name: 'hub-to-spoke'
  properties: union(peerAccess, { remoteVirtualNetwork: { id: vnets[1].id } })
  dependsOn: [
    vnetsAvm
  ]
}
resource spokeToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: vnets[1]
  name: 'spoke-to-hub'
  properties: union(peerAccess, { remoteVirtualNetwork: { id: vnets[0].id } })
  dependsOn: [hubToSpoke, vnetsAvm]
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = if (enableMonitoring) {
  name: 'law-${prefix}'
  location: location
  tags: resourceTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource networkDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [
  for (role, i) in roles: if (enableMonitoring) {
    name: 'network-diagnostics'
    scope: vnets[i]
    properties: {
      workspaceId: workspace!.id
      logs: [{ category: 'VMProtectionAlerts', enabled: true }]
    }
    dependsOn: [
      vnetsAvm
    ]
  }
]
resource securityDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [
  for (role, i) in roles: if (enableMonitoring) {
    name: 'security-diagnostics'
    scope: securityGroups[i]
    properties: {
      workspaceId: workspace!.id
      logs: [
        { category: 'NetworkSecurityGroupEvent', enabled: true }
        { category: 'NetworkSecurityGroupRuleCounter', enabled: true }
      ]
    }
  }
]

resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [
  for (role, i) in roles: if (withProbes) {
    name: 'nic-${prefix}-${role}'
    location: location
    tags: resourceTags
    properties: {
      ipConfigurations: [
        for (family, j) in families: {
          name: family
          properties: {
            privateIPAllocationMethod: 'Static'
            privateIPAddressVersion: j == 0 ? 'IPv4' : 'IPv6'
            privateIPAddress: probes[i][family]
            primary: j == 0
            subnet: { id: '${vnets[i].id}/subnets/snet-workload' }
          }
        }
      ]
    }
    dependsOn: [
      vnetsAvm
    ]
  }
]

resource vms 'Microsoft.Compute/virtualMachines@2024-11-01' = [
  for (role, i) in roles: if (withProbes) {
    name: 'vm-${prefix}-${role}'
    location: location
    tags: resourceTags
    identity: { type: 'SystemAssigned' }
    properties: {
      hardwareProfile: { vmSize: 'Standard_B2s' }
      networkProfile: { networkInterfaces: [{ id: nics[i]!.id, properties: { primary: true } }] }
      osProfile: {
        computerName: 'vm-${prefix}-${role}'
        adminUsername: probeAdminUsername
        customData: base64(replace(
          replace(probeScript, '@@PEER4@@', probes[1 - i].ipv4),
          '@@PEER6@@',
          probes[1 - i].ipv6
        ))
        linuxConfiguration: {
          disablePasswordAuthentication: true
          ssh: { publicKeys: [{ path: '/home/${probeAdminUsername}/.ssh/authorized_keys', keyData: probeKey }] }
        }
      }
      storageProfile: {
        imageReference: { publisher: 'Debian', offer: 'debian-13', sku: '13-gen2', version: 'latest' }
        osDisk: {
          createOption: 'FromImage'
          caching: 'ReadWrite'
          managedDisk: { storageAccountType: 'StandardSSD_LRS' }
          deleteOption: 'Delete'
        }
      }
      diagnosticsProfile: { bootDiagnostics: { enabled: true } }
    }
    dependsOn: [spokeToHub]
  }
]

output subnetPrefixes object = { hub: subnets[0], spoke: subnets[1] }
output probeAddresses object = withProbes ? { hub: probes[0], spoke: probes[1] } : {}
output probeVmNames object = withProbes ? { hub: vms[0]!.name, spoke: vms[1]!.name } : {}
