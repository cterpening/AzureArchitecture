@description('Azure region (must support Availability Zones)')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'az-pattern'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@secure()
param adminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var vnetName = 'vnet-${workload}-${environment}'
var pipName = 'pip-lb-${workload}-${environment}'
var lbName = 'lb-${workload}-${environment}'
var vmssName = 'vmss-${workload}-${environment}'
var redisName = 'redis-${workload}-${environment}'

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
    subnets: [
      {
        name: 'snet-app'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
      {
        name: 'snet-lb'
        properties: {
          addressPrefix: '10.0.2.0/24'
        }
      }
    ]
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: pipName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  zones: [
    '1'
    '2'
    '3'
  ]
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// The load balancer module preserves the original frontend placement and backend pool identifiers. Probes and load-balancing rules explicitly request the standard service defaults where the original omitted them.
module lbAvm 'br/public:avm/res/network/load-balancer:0.8.0' = {
  name: 'avm-${uniqueString(deployment().name, lbName, 'lb')}'
  params: {
    skuName: 'Standard'
    frontendIPConfigurations: [
      {
        name: 'fe-config'
        publicIPAddressResourceId: pip.id
        availabilityZones: [
          1
          2
          3
        ]
      }
    ]
    name: lbName
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2023-03-01' = {
  name: vmssName
  location: location
  tags: tags
  zones: [
    '1'
    '2'
    '3'
  ]
  sku: {
    name: 'Standard_D2s_v3'
    capacity: 3
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    zoneBalance: true
    upgradePolicy: {
      mode: 'Automatic'
    }
    virtualMachineProfile: {
      osProfile: {
        computerNamePrefix: 'vmss'
        adminUsername: 'azureadmin'
        adminPassword: adminPassword
        linuxConfiguration: {
          disablePasswordAuthentication: false
        }
      }
      storageProfile: {
        imageReference: {
          publisher: 'Canonical'
          offer: 'ubuntu-24_04-lts'
          sku: 'server'
          version: 'latest'
        }
        osDisk: {
          createOption: 'FromImage'
          managedDisk: {
            storageAccountType: 'Premium_LRS'
          }
        }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'nic-vmss'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'ipconfig'
                  properties: {
                    subnet: {
                      id: '${vnet.id}/subnets/snet-app'
                    }
                  }
                }
              ]
            }
          }
        ]
      }
    }
  }
}

resource redisCache 'Microsoft.Cache/redis@2023-08-01' = {
  name: redisName
  location: location
  tags: tags
  zones: [
    '1'
    '2'
  ]
  properties: {
    sku: {
      name: 'Premium'
      family: 'P'
      capacity: 1
    }
    redisVersion: '6'
  }
}
