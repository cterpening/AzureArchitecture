@description('Project name (max 14 chars, lowercase alphanumeric).')
@maxLength(14)
param projectName string

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region.')
param location string = resourceGroup().location

@description('VM size for the CycleCloud server.')
param cyclecloudVmSize string = 'Standard_D4s_v3'

@description('SSH public key for the CycleCloud VM admin user.')
@secure()
param sshPublicKey string

@description('CIDR for the virtual network.')
param vnetCidr string = '10.0.0.0/16'

@description('CIDR for the CycleCloud server subnet.')
param cyclecloudSubnetCidr string = '10.0.0.0/24'

@description('CIDR for the HPC compute nodes subnet.')
param hpcSubnetCidr string = '10.0.1.0/24'

@description('Log Analytics retention in days.')
param logRetentionDays int = 30

@description('Resource owner.')
param owner string

@description('Cost center.')
param costCenter string

@description('Additional tags.')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = take(uniqueString(resourceGroup().id, projectName), 6)
var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Internal'
  },
  tags
)

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetCidr
      ]
    }
    subnets: [
      {
        name: 'snet-cyclecloud'
        properties: {
          addressPrefix: cyclecloudSubnetCidr
        }
      }
      {
        name: 'snet-hpc-nodes'
        properties: {
          addressPrefix: hpcSubnetCidr
        }
      }
    ]
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${projectName}${resourceSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource cyclecloudLockerContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/cyclecloud-locker'
  properties: {
    publicAccess: 'None'
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2023-04-01' existing = {
  name: 'nic-cyclecloud-${resourceSuffix}'
}

// The VM module manages the original NIC under the same resource ID. If the original omits an OS disk name, the module explicitly names it <VM>-disk-os-01. The configuration keeps the Azure ARM Detach behavior for persistent OS disks and NICs. Offline comparison resolves only the synthetic administrator username in the compiled test copy.
module cyclecloudVmAvm 'br/public:avm/res/compute/virtual-machine:0.23.0' = {
  name: 'avm-${uniqueString(deployment().name, 'vm-cyclecloud-${resourceSuffix}', 'cyclecloudVm')}'
  params: {
    osType: 'Linux'
    vmSize: cyclecloudVmSize
    availabilityZone: -1
    plan: {
      name: 'cyclecloud8-gen2'
      product: 'azure-cyclecloud'
      publisher: 'azurecyclecloud'
    }
    imageReference: {
      publisher: 'azurecyclecloud'
      offer: 'azure-cyclecloud'
      sku: 'cyclecloud8-gen2'
      version: 'latest'
    }
    osDisk: {
      caching: 'ReadWrite'
      managedDisk: {
        storageAccountType: 'Premium_LRS'
      }
      createOption: 'FromImage'
      deleteOption: 'Detach'
    }
    computerName: 'cyclecloud'
    adminUsername: 'azureadmin'
    disablePasswordAuthentication: true
    publicKeys: [
      {
        path: '/home/azureadmin/.ssh/authorized_keys'
        keyData: sshPublicKey
      }
    ]
    nicConfigurations: [
      {
        ipConfigurations: [
          {
            name: 'internal'
            subnetResourceId: '${vnet.id}/subnets/snet-cyclecloud'
            privateIPAllocationMethod: 'Dynamic'
          }
        ]
        enableAcceleratedNetworking: false
        name: 'nic-cyclecloud-${resourceSuffix}'
        deleteOption: 'Detach'
        tags: commonTags
      }
    ]
    name: 'vm-cyclecloud-${resourceSuffix}'
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource cyclecloudVm 'Microsoft.Compute/virtualMachines@2023-09-01' existing = {
  name: 'vm-cyclecloud-${resourceSuffix}'
}

var contributorRoleId = 'b24988ac-6180-42a0-ab88-20f7382dd24c'

resource cyclecloudContributorRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, cyclecloudVm.id, contributorRoleId)
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', contributorRoleId)
    principalId: cyclecloudVm.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    cyclecloudVmAvm
  ]
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-storage'
  scope: storageAccount
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output resourceGroupName string = resourceGroup().name
output cyclecloudVmPrivateIp string = nic.properties.ipConfigurations[0].properties.privateIPAddress
output cyclecloudVmId string = cyclecloudVm.id
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
