@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'compute-team@example.com'
@description('Cost center')
param costCenter string = 'CC-COMPUTE-001'

@secure()
param adminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'vmss'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-vmss-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/16'] }
    subnets: [
      {
        name: 'snet-vmss'
        properties: { addressPrefix: '10.0.1.0/24' }
      }
    ]
  }
}

// The VMSS module uses Uniform orchestration and preserves the original health-extension and repair settings. Its scale-set defaults explicitly use regular priority, the standard scale-in rule and one platform fault domain. The snapshot resolves only the synthetic administrator username from the already built module.
module vmssAvm 'br/public:avm/res/compute/virtual-machine-scale-set:0.12.0' = {
  name: 'avm-${uniqueString(deployment().name, 'vmss-${environment}', 'vmss')}'
  params: {
    osType: 'Linux'
    availabilityZones: []
    patchMode: ''
    publicKeys: []
    upgradePolicyMode: 'Automatic'
    automaticRepairsPolicyEnabled: false
    overprovision: true
    singlePlacementGroup: true
    adminPassword: adminPassword
    extensionHealthConfig: { enabled: false }
    orchestrationMode: 'Uniform'
    encryptionAtHost: false
    bootDiagnosticEnabled: false
    skuName: 'Standard_D2s_v3'
    skuCapacity: 2
    imageReference: {
      publisher: 'Canonical'
      offer: '0001-com-ubuntu-server-jammy'
      sku: '22_04-lts'
      version: 'latest'
    }
    osDisk: {
      createOption: 'FromImage'
      managedDisk: { storageAccountType: 'Standard_LRS' }
    }
    vmNamePrefix: 'vmss'
    adminUsername: 'azureuser'
    nicConfigurations: [
      {
        ipConfigurations: [
          {
            name: 'ipconfig'
            properties: {
              subnet: {
                id: '${vnet.id}/subnets/snet-vmss'
              }
            }
          }
        ]
        enableAcceleratedNetworking: false
        name: 'nic-vmss'
      }
    ]
    name: 'vmss-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' existing = {
  name: 'vmss-${environment}'
}

output vmssId string = vmss.id
