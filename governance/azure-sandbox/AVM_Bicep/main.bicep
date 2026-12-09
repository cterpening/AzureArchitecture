@minLength(3)
@maxLength(12)
param prefix string = 'sanddev'
param location string = resourceGroup().location
@minValue(0)
@maxValue(63)
param networkSlot int = 0
param enableMonitoring bool = true
param linuxAdminUsername string = 'sandboxops'
param tags object = {}

@sealed()
type SandboxModules = {
  applicationNetwork: bool?
  bastion: bool?
  linuxJumpbox: bool?
  linuxWorkload: bool?
  sshPublicKey: string?
  operatorGroupId: string?
}
param modules SandboxModules = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var appEnabled = modules.?applicationNetwork ?? false
var bastionEnabled = modules.?bastion ?? false
var linuxEnabled = modules.?linuxJumpbox ?? false
var workloadEnabled = modules.?linuxWorkload ?? false
var sshKey = trim(modules.?sshPublicKey ?? '')
var groupId = modules.?operatorGroupId ?? ''
var grantAccess = !empty(groupId)
var allowedPrefixChars = 'abcdefghijklmnopqrstuvwxyz0123456789'
var nameOK = contains('abcdefghijklmnopqrstuvwxyz', substring(prefix, 0, 1)) && empty(filter(
  range(0, length(prefix)),
  i => !contains(allowedPrefixChars, substring(prefix, i, 1))
))
var modulesOK = (!bastionEnabled || appEnabled) && (!linuxEnabled || bastionEnabled) && (!workloadEnabled || linuxEnabled)
var keyOK = linuxEnabled ? (startsWith(sshKey, 'ssh-rsa ') && length(split(sshKey, ' ')[1]) >= 300) : empty(sshKey)
var idParts = split(groupId, '-')
var idChars = replace(toLower(groupId), '-', '')
var idOK = empty(groupId) || (linuxEnabled && length(groupId) == 36 && map(idParts, part => length(part)) == [
  8
  4
  4
  4
  12
] && empty(filter(range(0, length(idChars)), i => !contains('0123456789abcdef', substring(idChars, i, 1)))))
var label = nameOK && modulesOK && keyOK && idOK
  ? prefix
  : fail('Invalid sandbox prefix, module dependency, SSH key or operator group.')
var resourceTags = union(
  {
    Environment: 'Sandbox'
    Workload: prefix
    ManagedBy: 'Bicep'
    Owner: 'Platform'
    CostCenter: 'Sandbox'
    DataClassification: 'Internal'
  },
  tags
)
var block = cidrSubnet('10.0.0.0/8', 14, networkSlot)
var sharedCidr = cidrSubnet(block, 16, 1)
var appCidr = cidrSubnet(block, 16, 2)
var bastionCidr = cidrSubnet(sharedCidr, 26, 0)
var workloadCidr = cidrSubnet(appCidr, 24, 1)

resource shared 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${label}-shared'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: [sharedCidr] }
    subnets: [{ name: 'AzureBastionSubnet', properties: { addressPrefix: bastionCidr } }]
  }
}
var sshRule = {
  name: 'bastion-ssh'
  properties: {
    priority: 100
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '22'
    sourceAddressPrefix: bastionCidr
    destinationAddressPrefix: workloadCidr
  }
}
var denyRule = {
  name: 'deny-other-inbound'
  properties: {
    priority: 200
    direction: 'Inbound'
    access: 'Deny'
    protocol: '*'
    sourcePortRange: '*'
    destinationPortRange: '*'
    sourceAddressPrefix: '*'
    destinationAddressPrefix: '*'
  }
}
resource nsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = if (appEnabled) {
  name: 'nsg-${label}-app'
  location: location
  tags: resourceTags
  properties: { securityRules: bastionEnabled ? [sshRule, denyRule] : [denyRule] }
}
resource egressIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = if (workloadEnabled) {
  name: 'pip-${label}-egress'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static', publicIPAddressVersion: 'IPv4' }
}
module natAvm 'br/public:avm/res/network/nat-gateway:2.1.1' = if (workloadEnabled) {
  name: 'avm-${uniqueString(deployment().name, 'nat-${label}', 'nat')}'
  params: {
    natGatewaySku: 'Standard'
    availabilityZone: -1
    idleTimeoutInMinutes: 4
    publicIpResourceIds: [
      egressIp!.id
    ]
    name: 'nat-${label}'
    location: location
    tags: resourceTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource nat 'Microsoft.Network/natGateways@2024-05-01' existing = if (workloadEnabled) {
  name: 'nat-${label}'
}
resource dataDisk 'Microsoft.Compute/disks@2024-03-02' = if (workloadEnabled) {
  name: 'disk-${label}-data'
  location: location
  tags: resourceTags
  sku: { name: 'Premium_LRS' }
  properties: { creationData: { createOption: 'Empty' }, diskSizeGB: 32 }
}
resource app 'Microsoft.Network/virtualNetworks@2024-05-01' = if (appEnabled) {
  name: 'vnet-${label}-app'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: [appCidr] }
    subnets: [
      {
        name: 'snet-app'
        properties: {
          addressPrefix: workloadCidr
          defaultOutboundAccess: false
          networkSecurityGroup: { id: nsg!.id }
          ...(workloadEnabled ? { natGateway: { id: nat!.id } } : {})
        }
      }
    ]
  }
  dependsOn: [
    natAvm
  ]
}
var peerProperties = {
  allowVirtualNetworkAccess: true
  allowForwardedTraffic: false
  allowGatewayTransit: false
  useRemoteGateways: false
}
resource outbound 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = if (appEnabled) {
  parent: shared
  name: 'shared-to-app'
  properties: union(peerProperties, { remoteVirtualNetwork: { id: app!.id } })
}
resource inbound 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = if (appEnabled) {
  parent: app
  name: 'app-to-shared'
  properties: union(peerProperties, { remoteVirtualNetwork: { id: shared.id } })
  dependsOn: [outbound]
}
resource publicIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = if (bastionEnabled) {
  name: 'pip-${label}-bastion'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static', publicIPAddressVersion: 'IPv4' }
}
resource bastion 'Microsoft.Network/bastionHosts@2024-05-01' = if (bastionEnabled) {
  name: 'bas-${label}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: {
    enableTunneling: true
    ipConfigurations: [
      {
        name: 'management'
        properties: {
          subnet: { id: '${shared.id}/subnets/AzureBastionSubnet' }
          publicIPAddress: { id: publicIp!.id }
        }
      }
    ]
  }
}
resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = if (linuxEnabled) {
  name: 'nic-${label}-linux'
  location: location
  tags: resourceTags
  properties: {
    ipConfigurations: [
      {
        name: 'private'
        properties: { privateIPAllocationMethod: 'Dynamic', subnet: { id: '${app!.id}/subnets/snet-app' } }
      }
    ]
  }
}
resource jump 'Microsoft.Compute/virtualMachines@2024-11-01' = if (linuxEnabled) {
  name: 'vm-${label}-linux'
  location: location
  tags: resourceTags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v5' }
    networkProfile: { networkInterfaces: [{ id: nic!.id }] }
    securityProfile: { securityType: 'TrustedLaunch', uefiSettings: { secureBootEnabled: true, vTpmEnabled: true } }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: {
        createOption: 'FromImage'
        caching: 'ReadWrite'
        managedDisk: { storageAccountType: 'StandardSSD_LRS' }
        deleteOption: 'Delete'
      }
      ...(workloadEnabled
        ? {
            dataDisks: [
              {
                name: dataDisk!.name
                lun: 0
                caching: 'ReadOnly'
                createOption: 'Attach'
                deleteOption: 'Detach'
                managedDisk: { id: dataDisk!.id }
              }
            ]
          }
        : {})
    }
    osProfile: {
      computerName: 'jump-${label}'
      adminUsername: linuxAdminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [{ path: '/home/${linuxAdminUsername}/.ssh/authorized_keys', keyData: sshKey }] }
      }
    }
  }
}
var readerRole = subscriptionResourceId(
  'Microsoft.Authorization/roleDefinitions',
  'acdd72a7-3385-48ef-bd42-f606fba81ae7'
)
resource readervm 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (grantAccess) {
  scope: jump
  name: guid(jump!.id, groupId, readerRole)
  properties: { roleDefinitionId: readerRole, principalType: 'Group', principalId: groupId }
}
resource readernic 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (grantAccess) {
  scope: nic
  name: guid(nic!.id, groupId, readerRole)
  properties: { roleDefinitionId: readerRole, principalType: 'Group', principalId: groupId }
}
resource readerapp 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (grantAccess) {
  scope: app
  name: guid(app!.id, groupId, readerRole)
  properties: { roleDefinitionId: readerRole, principalType: 'Group', principalId: groupId }
}
resource readerbastion 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (grantAccess) {
  scope: bastion
  name: guid(bastion!.id, groupId, readerRole)
  properties: { roleDefinitionId: readerRole, principalType: 'Group', principalId: groupId }
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = if (enableMonitoring) {
  name: 'law-${label}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource networkLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'sandbox-network'
  scope: shared
  properties: { workspaceId: workspace!.id, logs: [{ category: 'VMProtectionAlerts', enabled: true }] }
}
resource bastionLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring && bastionEnabled) {
  name: 'sandbox-access'
  scope: bastion
  properties: { workspaceId: workspace!.id, logs: [{ category: 'BastionAuditLogs', enabled: true }] }
}
output sharedNetworkId string = shared.id
output linuxVmId string? = linuxEnabled ? jump!.id : null
output bastionName string? = bastionEnabled ? bastion!.name : null
