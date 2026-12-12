@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'confidential-computing'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Confidential'

@secure()
param adminPassword string = ''

type operatorProfile = {
  groupId: string
  workspaceId: string
  bootstrapPublicKey: string
}

param operatorAccess operatorProfile?

type researchProfile = {
  releaseSubnetId: string
  blobDnsZoneId: string
  auditWorkspaceId: string
  principals: {
    owner: string
    researcher: string
    reviewer: string
    publisher: string
    consumer: string
  }
}

@description('Optional controlled analysis and release stores, network settings and five Entra object IDs.')
param researchExport researchProfile?

var principalIds = map(items(researchExport.?principals ?? {}), pair => toLower(pair.value))

module controlledExport '../research/deployment.json' = if (researchExport != null) {
  name: 'controlled-research-export'
  params: {
    settings: length(union(principalIds, principalIds)) == 5 ? researchExport! : fail('Use five different identities for the research roles.')
    researchSubnetId: '${vnet.id}/subnets/snet-confidential'
    location: location
    tags: tags
  }
}

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var vnetName = 'vnet-${workload}-${environment}'
var nicName = 'nic-sgx-${environment}'
var vmName = 'vm-sgx-${environment}'

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: concat([
      {
        name: 'snet-confidential'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ], operatorAccess == null ? [] : [{name: 'AzureBastionSubnet', properties: {addressPrefix: '10.0.2.0/26'}}])
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2023-04-01' = {
  name: nicName
  location: location
  tags: tags
  properties: {
    ...(operatorAccess == null ? {} : {networkSecurityGroup: {id: guestNsg!.id}})
    ipConfigurations: [
      {
        name: 'internal'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/snet-confidential'
          }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

resource sgxVm 'Microsoft.Compute/virtualMachines@2023-03-01' = {
  name: vmName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    hardwareProfile: {
      vmSize: 'Standard_DC2s_v3'
    }
    osProfile: {
      computerName: vmName
      adminUsername: 'azureadmin'
      ...(operatorAccess == null ? {adminPassword: !empty(adminPassword) ? adminPassword : fail('Supply an administrator password or select the operator profile.')} : {})
      linuxConfiguration: {
        disablePasswordAuthentication: operatorAccess != null
        ...(operatorAccess == null ? {} : {
          ssh: { publicKeys: [{path: '/home/azureadmin/.ssh/authorized_keys', keyData: operatorAccess!.bootstrapPublicKey}] }
        })
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
        caching: 'ReadWrite'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
        }
      ]
    }
  }
}

resource guestNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = if (operatorAccess != null) {
  name: 'nsg-operator-${environment}'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowBastionSSH'
        properties: {
          priority: 100
          access: 'Allow'
          direction: 'Inbound'
          protocol: 'Tcp'
          sourceAddressPrefix: '10.0.2.0/26'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '22'
        }
      }
      {
        name: 'DenyOtherInbound'
        properties: {
          priority: 110
          access: 'Deny'
          direction: 'Inbound'
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}
module operator '../operator-path/access.bicep' = if (operatorAccess != null) {
  name: 'operator-guest-audit'
  params: {
    vmName: sgxVm.name
    nicName: nic.name
    bastionSubnetId: '${vnet.id}/subnets/AzureBastionSubnet'
    operatorId: operatorAccess!.groupId
    workspaceId: operatorAccess!.workspaceId
    location: location
    tags: tags
  }
}
