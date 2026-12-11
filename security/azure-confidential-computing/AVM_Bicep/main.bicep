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
param adminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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
    subnets: [
      {
        name: 'snet-confidential'
        properties: {
          addressPrefix: '10.0.1.0/24'
        }
      }
    ]
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2023-04-01' existing = {
  name: nicName
}

// The VM module manages the original NIC under the same resource ID. If the original omits an OS disk name, the module explicitly names it <VM>-disk-os-01. The configuration keeps the Azure ARM Detach behavior for persistent OS disks and NICs. Offline comparison resolves only the synthetic administrator username in the compiled test copy.
module sgxVmAvm 'br/public:avm/res/compute/virtual-machine:0.23.0' = {
  name: 'avm-${uniqueString(deployment().name, vmName, 'sgxVm')}'
  params: {
    osType: 'Linux'
    vmSize: 'Standard_DC2s_v3'
    availabilityZone: -1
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
      deleteOption: 'Detach'
    }
    computerName: vmName
    adminUsername: 'azureadmin'
    adminPassword: adminPassword
    disablePasswordAuthentication: false
    nicConfigurations: [
      {
        ipConfigurations: [
          {
            name: 'internal'
            subnetResourceId: '${vnet.id}/subnets/snet-confidential'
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
