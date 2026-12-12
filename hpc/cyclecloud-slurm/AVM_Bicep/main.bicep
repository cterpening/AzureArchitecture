type HeatVolume = {
  poolId: string
  delegatedSubnet: string
  bootstrapAddress: string
  workerCidr: string
  serviceLevel: 'Standard' | 'Premium' | 'Ultra'
  volumeName: string
}
param heatVolume HeatVolume?

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'cyclecloud-slurm'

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
var storageAccountName = 'sthpc${environment}'
var nicName = 'nic-cyclecloud-${environment}'
var vmName = 'vm-cyclecloud-${environment}'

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
        name: 'snet-hpc'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ]
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Premium_LRS'
  }
  kind: 'FileStorage'
  properties: {
    supportsHttpsTrafficOnly: true
  }
}

resource slurmShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' = {
  name: '${storageAccountName}/default/slurm-shared'
  properties: {
    shareQuota: 100
  }
  dependsOn: [
    storageAccount
  ]
}

resource nic 'Microsoft.Network/networkInterfaces@2023-04-01' existing = {
  name: nicName
}

// The VM module manages the original NIC under the same resource ID. If the original omits an OS disk name, the module explicitly names it <VM>-disk-os-01. The configuration keeps the Azure ARM Detach behavior for persistent OS disks and NICs. Offline comparison resolves only the synthetic administrator username in the compiled test copy.
module cyclecloudVmAvm 'br/public:avm/res/compute/virtual-machine:0.23.0' = {
  name: 'avm-${uniqueString(deployment().name, vmName, 'cyclecloudVm')}'
  params: {
    osType: 'Linux'
    vmSize: 'Standard_D4s_v3'
    availabilityZone: -1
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
      caching: 'ReadWrite'
      deleteOption: 'Detach'
    }
    computerName: vmName
    adminUsername: 'hpcadmin'
    adminPassword: adminPassword
    disablePasswordAuthentication: false
    nicConfigurations: [
      {
        ipConfigurations: [
          {
            name: 'internal'
            subnetResourceId: '${vnet.id}/subnets/snet-hpc'
            privateIPAllocationMethod: 'Dynamic'
          }
        ]
        enableAcceleratedNetworking: false
        name: nicName
        deleteOption: 'Detach'
        tags: tags
      }
    ]
    name: vmName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

var pool = split(heatVolume.?poolId ?? '/subscriptions/${subscription().subscriptionId}/resourceGroups/${resourceGroup().name}/providers/Microsoft.NetApp/netAppAccounts/none/capacityPools/none', '/')
module heat '../bicep/heat-volume.bicep' = if (heatVolume != null) {
  name: 'slurm-heat-volume'
  scope: resourceGroup(pool[2], pool[4])
  params: {
    account: pool[8]
    pool: pool[10]
    location: location
    volume: heatVolume!.volumeName
    delegatedSubnet: heatVolume!.delegatedSubnet
    bootstrapAddress: heatVolume!.bootstrapAddress
    workerCidr: heatVolume!.workerCidr
    serviceLevel: heatVolume!.serviceLevel
    tags: tags
  }
}
output heatVolumeId string? = heat.?outputs.volumeId
