@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('VNet address space')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Workload subnet prefix')
param workloadSubnetPrefix string = '10.0.1.0/24'

@description('Bastion subnet prefix — use /26 or larger for new deployments')
param bastionSubnetPrefix string = '10.0.255.0/26'

@description('Public IP prefix length (28–31)')
@minValue(28)
@maxValue(31)
param publicIpPrefixLength int = 31

@description('NAT Gateway TCP idle timeout in minutes (4–120)')
@minValue(4)
@maxValue(120)
param idleTimeoutMinutes int = 10

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Network-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Add a private Windows Server instance on the workload subnet.')
param enableWindowsVm bool = false

@description('For a private Windows VM, send Bastion session audit logs to the workspace.')
param enableWindowsAccessLogs bool = true

@secure()
@minLength(12)
@maxLength(123)
@description('Supply the local administrator password from Key Vault when enabling the VM.')
param windowsAdminPassword string?

@description('Pin an available marketplace version for a controlled release.')
param windowsImageVersion string = 'latest'

@minLength(1)
@maxLength(20)
@description('Local Windows administrator login.')
param windowsAdminUsername string = 'vmoperator'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var natPipName = 'pip-nat-${projectName}-${environment}-${resourceSuffix}'
var natPipPrefixName = 'pip-prefix-${projectName}-${environment}-${resourceSuffix}'
var natGatewayName = 'ng-${projectName}-${environment}-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var nsgWorkloadName = 'nsg-workload-${resourceSuffix}'
var bastionPipName = 'pip-bastion-${projectName}-${environment}-${resourceSuffix}'
var bastionName = 'bas-${projectName}-${environment}-${resourceSuffix}'
var originalFlowStorageName = 'stflow${projectName}${resourceSuffix}'
var validStorageChars = 'abcdefghijklmnopqrstuvwxyz0123456789'
var invalidStorageChars = filter(
  range(0, length(originalFlowStorageName)),
  i => !contains(validStorageChars, substring(originalFlowStorageName, i, 1))
)
var flowStorageName = length(originalFlowStorageName) <= 24 && empty(invalidStorageChars)
  ? originalFlowStorageName
  : 'stflow${uniqueString(resourceGroup().id, projectName, resourceSuffix)}'
var windowsName = 'vm-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// Public IPs + prefix for NAT Gateway
// ---------------------------------------------------------------------------

resource natPipPrefix 'Microsoft.Network/publicIPPrefixes@2023-04-01' = {
  name: natPipPrefixName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    prefixLength: publicIpPrefixLength
    publicIPAddressVersion: 'IPv4'
  }
}

resource natPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: natPipName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

// ---------------------------------------------------------------------------
// NAT Gateway
// ---------------------------------------------------------------------------

module natGatewayAvm 'br/public:avm/res/network/nat-gateway:2.1.1' = {
  name: 'avm-${uniqueString(deployment().name, natGatewayName, 'natGateway')}'
  params: {
    availabilityZone: int('1')
    natGatewaySku: 'Standard'
    publicIpResourceIds: map(
      [
        {
          id: natPip.id
        }
      ],
      endpoint => endpoint.id
    )
    publicIPPrefixResourceIds: map(
      [
        {
          id: natPipPrefix.id
        }
      ],
      endpoint => endpoint.id
    )
    name: natGatewayName
    location: location
    tags: commonTags
    idleTimeoutInMinutes: idleTimeoutMinutes
    enableTelemetry: enableAvmTelemetry
  }
}

resource natGateway 'Microsoft.Network/natGateways@2023-04-01' existing = {
  name: natGatewayName
}

// ---------------------------------------------------------------------------
// NSG — workload subnet
// ---------------------------------------------------------------------------

resource nsgWorkload 'Microsoft.Network/networkSecurityGroups@2023-04-01' = {
  name: nsgWorkloadName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowVnetInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'DenyInternetInbound'
        properties: {
          priority: 200
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Virtual Network + subnets
// ---------------------------------------------------------------------------

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-workload'
        properties: {
          addressPrefix: workloadSubnetPrefix
          natGateway: {
            id: natGateway.id
          }
          networkSecurityGroup: {
            id: nsgWorkload.id
          }
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: bastionSubnetPrefix
        }
      }
    ]
  }
  dependsOn: [
    natGatewayAvm
  ]
}

// ---------------------------------------------------------------------------
// Azure Bastion
// ---------------------------------------------------------------------------

resource bastionPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: bastionPipName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

resource bastion 'Microsoft.Network/bastionHosts@2023-04-01' = {
  name: bastionName
  location: location
  tags: commonTags
  sku: {
    name: 'Basic'
  }
  properties: {
    ipConfigurations: [
      {
        name: 'configuration'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureBastionSubnet'
          }
          publicIPAddress: {
            id: bastionPip.id
          }
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Flow logs storage account
// ---------------------------------------------------------------------------

resource flowStorage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: flowStorageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

resource windowsBastionAudit 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableWindowsVm && enableWindowsAccessLogs) {
  name: 'windows-bastion-audit'
  scope: bastion
  properties: {
    workspaceId: logAnalytics.id
    logAnalyticsDestinationType: 'Dedicated'
    logs: [
      {
        category: 'BastionAuditLogs'
        enabled: true
      }
    ]
  }
}

resource windowsNsg 'Microsoft.Network/networkSecurityGroups@2023-04-01' = if (enableWindowsVm) {
  name: 'nsg-${windowsName}'
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowBastionRdp'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: bastionSubnetPrefix
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'DenyOtherInbound'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource windowsNic 'Microsoft.Network/networkInterfaces@2023-04-01' = if (enableWindowsVm) {
  name: 'nic-${windowsName}'
  location: location
  tags: commonTags
  properties: {
    networkSecurityGroup: { id: windowsNsg!.id }
    ipConfigurations: [
      {
        name: 'private'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: { id: '${vnet.id}/subnets/snet-workload' }
        }
      }
    ]
  }
}

resource windowsData 'Microsoft.Compute/disks@2024-03-02' = if (enableWindowsVm) {
  name: 'disk-${windowsName}-data'
  location: location
  zones: ['1']
  sku: { name: 'Premium_LRS' }
  tags: commonTags
  properties: { creationData: { createOption: 'Empty' }, diskSizeGB: 32 }
}

resource windowsVm 'Microsoft.Compute/virtualMachines@2024-11-01' = if (enableWindowsVm) {
  name: windowsName
  location: location
  zones: ['1']
  identity: { type: 'SystemAssigned' }
  tags: commonTags
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v5' }
    securityProfile: {
      securityType: 'TrustedLaunch'
      uefiSettings: { secureBootEnabled: true, vTpmEnabled: true }
    }
    storageProfile: {
      imageReference: {
        publisher: 'MicrosoftWindowsServer'
        offer: 'WindowsServer'
        sku: '2025-datacenter-azure-edition'
        version: windowsImageVersion
      }
      osDisk: {
        createOption: 'FromImage'
        caching: 'ReadWrite'
        managedDisk: { storageAccountType: 'Premium_LRS' }
        deleteOption: 'Delete'
      }
      dataDisks: [
        {
          lun: 0
          name: windowsData!.name
          createOption: 'Attach'
          caching: 'ReadOnly'
          managedDisk: { id: windowsData!.id }
          deleteOption: 'Detach'
        }
      ]
    }
    networkProfile: { networkInterfaces: [{ id: windowsNic!.id }] }
    osProfile: {
      computerName: 'win${take(uniqueString(resourceGroup().id, windowsName), 12)}'
      adminUsername: windowsAdminUsername
      adminPassword: windowsAdminPassword ?? fail('Enabling the Windows VM requires a 12 to 123 character administrator password.')
      windowsConfiguration: {
        enableAutomaticUpdates: true
        provisionVMAgent: true
        patchSettings: { patchMode: 'AutomaticByPlatform', assessmentMode: 'AutomaticByPlatform' }
      }
    }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output natGatewayId string = natGateway.id
output natPublicIpAddress string = natPip.properties.ipAddress
output natPublicIpPrefix string = natPipPrefix.properties.ipPrefix
output vnetId string = vnet.id
output workloadSubnetId string = '${vnet.id}/subnets/snet-workload'
output bastionHostDnsName string = bastion.properties.dnsName
output logAnalyticsWorkspaceId string = logAnalytics.id

output windowsVmName string? = enableWindowsVm ? windowsVm!.name : null
