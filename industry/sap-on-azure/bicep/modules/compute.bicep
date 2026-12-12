param location string
param projectName string
param environment string
param sapSidLower string
param siteCode string = ''
param sapAscsInstanceNum int
param adminUsername string
@secure()
param adminSshPublicKey string
param enableHa bool
param fenceHana bool = false
param ascsVmSize string
param ascsOsDiskSizeGb int
param appServerCount int
param appVmSize string
param appOsDiskSizeGb int
param hanaVmSize string
param hanaOsDiskSizeGb int
param hanaDataDiskSizeGb int
param hanaLogDiskSizeGb int
param hanaSharedDiskSizeGb int
param hanaBackupDiskSizeGb int
param subnetAppId string
param subnetDbId string
param tags object

var ascsProbePort = 62100 + sapAscsInstanceNum
var hanaProbePort = fenceHana ? 62500 : 62503
var ascsCount = enableHa ? 2 : 1
var hanaCount = enableHa ? 2 : 1
var appIndices = [for i in range(0, appServerCount): i]

var sapImage = {
  publisher: 'SUSE'
  offer: 'sles-sap-15-sp5'
  sku: 'gen2'
  version: 'latest'
}

// ---------------------------------------------------------------------------
// Proximity Placement Group
// ---------------------------------------------------------------------------

resource ppg 'Microsoft.Compute/proximityPlacementGroups@2023-07-01' = {
  name: 'ppg-${projectName}-${environment}'
  location: location
  tags: tags
  properties: {
    proximityPlacementGroupType: 'Standard'
  }
}

// ---------------------------------------------------------------------------
// ASCS Availability Set
// ---------------------------------------------------------------------------

resource avsetAscs 'Microsoft.Compute/availabilitySets@2023-07-01' = {
  name: 'avset-ascs-${sapSidLower}-${environment}'
  location: location
  tags: tags
  sku: { name: 'Aligned' }
  properties: {
    platformFaultDomainCount: 2
    platformUpdateDomainCount: 2
    proximityPlacementGroup: { id: ppg.id }
  }
}

// ---------------------------------------------------------------------------
// ASCS Internal Load Balancer
// ---------------------------------------------------------------------------

resource ilbAscs 'Microsoft.Network/loadBalancers@2023-05-01' = if (enableHa) {
  name: 'ilb-ascs-${sapSidLower}-${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: {
    frontendIPConfigurations: [
      {
        name: 'ascs-frontend'
        properties: {
          subnet: { id: subnetAppId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
    backendAddressPools: [{ name: 'ascs-backend' }]
    probes: [
      {
        name: 'ascs-health-probe'
        properties: {
          protocol: 'Tcp'
          port: ascsProbePort
          intervalInSeconds: 5
          numberOfProbes: 2
        }
      }
    ]
    loadBalancingRules: [
      {
        name: 'ascs-ha-rule'
        properties: {
          protocol: 'All'
          frontendPort: 0
          backendPort: 0
          frontendIPConfiguration: { id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', 'ilb-ascs-${sapSidLower}-${environment}', 'ascs-frontend') }
          backendAddressPool: { id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'ilb-ascs-${sapSidLower}-${environment}', 'ascs-backend') }
          probe: { id: resourceId('Microsoft.Network/loadBalancers/probes', 'ilb-ascs-${sapSidLower}-${environment}', 'ascs-health-probe') }
          enableFloatingIP: true
          idleTimeoutInMinutes: 30
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// ASCS NICs and VMs
// ---------------------------------------------------------------------------

resource nicAscs 'Microsoft.Network/networkInterfaces@2023-05-01' = [for i in range(0, ascsCount): {
  name: 'nic-ascs-${sapSidLower}-${i}-${environment}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig'
        properties: {
          subnet: { id: subnetAppId }
          privateIPAllocationMethod: 'Dynamic'
          loadBalancerBackendAddressPools: enableHa ? [{ id: '${ilbAscs.id}/backendAddressPools/ascs-backend' }] : []
        }
      }
    ]
  }
}]

resource vmAscs 'Microsoft.Compute/virtualMachines@2023-07-01' = [for i in range(0, ascsCount): {
  name: 'vm-ascs-${sapSidLower}-${i}-${environment}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    availabilitySet: { id: avsetAscs.id }
    proximityPlacementGroup: { id: ppg.id }
    hardwareProfile: { vmSize: ascsVmSize }
    osProfile: {
      computerName: 'ascs-${sapSidLower}-${i}${siteCode}'
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: adminSshPublicKey }]
        }
      }
    }
    storageProfile: {
      imageReference: sapImage
      osDisk: {
        name: 'osdisk-ascs-${sapSidLower}-${i}-${environment}'
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Premium_LRS' }
        diskSizeGB: ascsOsDiskSizeGb
      }
    }
    networkProfile: {
      networkInterfaces: [{ id: nicAscs[i].id }]
    }
  }
}]

// ---------------------------------------------------------------------------
// App Server Availability Set, NICs, and VMs
// ---------------------------------------------------------------------------

resource avsetApp 'Microsoft.Compute/availabilitySets@2023-07-01' = {
  name: 'avset-app-${sapSidLower}-${environment}'
  location: location
  tags: tags
  sku: { name: 'Aligned' }
  properties: {
    platformFaultDomainCount: 2
    platformUpdateDomainCount: 5
    proximityPlacementGroup: { id: ppg.id }
  }
}

resource nicApp 'Microsoft.Network/networkInterfaces@2023-05-01' = [for i in appIndices: {
  name: 'nic-app-${sapSidLower}-${i}-${environment}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig'
        properties: {
          subnet: { id: subnetAppId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}]

resource vmApp 'Microsoft.Compute/virtualMachines@2023-07-01' = [for i in appIndices: {
  name: 'vm-app-${sapSidLower}-${i}-${environment}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    availabilitySet: { id: avsetApp.id }
    proximityPlacementGroup: { id: ppg.id }
    hardwareProfile: { vmSize: appVmSize }
    osProfile: {
      computerName: 'app-${sapSidLower}-${i}${siteCode}'
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: adminSshPublicKey }]
        }
      }
    }
    storageProfile: {
      imageReference: sapImage
      osDisk: {
        name: 'osdisk-app-${sapSidLower}-${i}-${environment}'
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Premium_LRS' }
        diskSizeGB: appOsDiskSizeGb
      }
    }
    networkProfile: {
      networkInterfaces: [{ id: nicApp[i].id }]
    }
  }
}]

// ---------------------------------------------------------------------------
// HANA Availability Set, ILB, NICs, VMs, and Data Disks
// ---------------------------------------------------------------------------

resource avsetHana 'Microsoft.Compute/availabilitySets@2023-07-01' = {
  name: 'avset-hana-${sapSidLower}-${environment}'
  location: location
  tags: tags
  sku: { name: 'Aligned' }
  properties: {
    platformFaultDomainCount: 2
    platformUpdateDomainCount: 2
    proximityPlacementGroup: { id: ppg.id }
  }
}

resource ilbHana 'Microsoft.Network/loadBalancers@2023-05-01' = if (enableHa) {
  name: 'ilb-hana-${sapSidLower}-${environment}'
  location: location
  tags: tags
  sku: { name: 'Standard' }
  properties: {
    frontendIPConfigurations: [
      {
        name: 'hana-frontend'
        properties: {
          subnet: { id: subnetDbId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
    backendAddressPools: [{ name: 'hana-backend' }]
    probes: [
      {
        name: 'hana-health-probe'
        properties: {
          protocol: 'Tcp'
          port: hanaProbePort
          intervalInSeconds: 5
          numberOfProbes: 2
        }
      }
    ]
    loadBalancingRules: [
      {
        name: 'hana-ha-rule'
        properties: {
          protocol: 'All'
          frontendPort: 0
          backendPort: 0
          frontendIPConfiguration: { id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', 'ilb-hana-${sapSidLower}-${environment}', 'hana-frontend') }
          backendAddressPool: { id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'ilb-hana-${sapSidLower}-${environment}', 'hana-backend') }
          probe: { id: resourceId('Microsoft.Network/loadBalancers/probes', 'ilb-hana-${sapSidLower}-${environment}', 'hana-health-probe') }
          enableFloatingIP: true
          idleTimeoutInMinutes: 30
        }
      }
    ]
  }
}

resource nicHana 'Microsoft.Network/networkInterfaces@2023-05-01' = [for i in range(0, hanaCount): {
  name: 'nic-hana-${sapSidLower}-${i}-${environment}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig'
        properties: {
          subnet: { id: subnetDbId }
          privateIPAllocationMethod: 'Dynamic'
          loadBalancerBackendAddressPools: enableHa ? [{ id: '${ilbHana.id}/backendAddressPools/hana-backend' }] : []
        }
      }
    ]
  }
}]

resource vmHana 'Microsoft.Compute/virtualMachines@2023-07-01' = [for i in range(0, hanaCount): {
  name: 'vm-hana-${sapSidLower}-${i}-${environment}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    availabilitySet: { id: avsetHana.id }
    proximityPlacementGroup: { id: ppg.id }
    hardwareProfile: { vmSize: hanaVmSize }
    osProfile: {
      computerName: 'hana-${sapSidLower}-${i}${siteCode}'
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: adminSshPublicKey }]
        }
      }
    }
    storageProfile: {
      imageReference: sapImage
      osDisk: {
        name: 'osdisk-hana-${sapSidLower}-${i}-${environment}'
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Premium_LRS' }
        diskSizeGB: hanaOsDiskSizeGb
      }
      dataDisks: [
        {
          lun: 0
          name: 'disk-hana-data-${sapSidLower}-${i}-${environment}'
          createOption: 'Empty'
          diskSizeGB: hanaDataDiskSizeGb
          managedDisk: { storageAccountType: 'Premium_LRS' }
          caching: 'None'
        }
        {
          lun: 1
          name: 'disk-hana-log-${sapSidLower}-${i}-${environment}'
          createOption: 'Empty'
          diskSizeGB: hanaLogDiskSizeGb
          managedDisk: { storageAccountType: 'Premium_LRS' }
          caching: 'None'
        }
        {
          lun: 2
          name: 'disk-hana-shared-${sapSidLower}-${i}-${environment}'
          createOption: 'Empty'
          diskSizeGB: hanaSharedDiskSizeGb
          managedDisk: { storageAccountType: 'Premium_LRS' }
          caching: 'ReadOnly'
        }
        {
          lun: 3
          name: 'disk-hana-backup-${sapSidLower}-${i}-${environment}'
          createOption: 'Empty'
          diskSizeGB: hanaBackupDiskSizeGb
          managedDisk: { storageAccountType: 'Standard_LRS' }
          caching: 'None'
        }
      ]
    }
    networkProfile: {
      networkInterfaces: [{ id: nicHana[i].id }]
    }
  }
}]

output ppgId string = ppg.id
output ascsVmIds array = [for i in range(0, ascsCount): vmAscs[i].id]
output hanaVmIds array = [for i in range(0, hanaCount): vmHana[i].id]

var hanaNames = [for i in range(0, hanaCount): 'vm-hana-${sapSidLower}-${i}-${environment}']
module fencing './hana-fencing.bicep' = if (fenceHana) {
  name: enableHa ? 'hana-peer-fencing' : fail('Enable high availability for HANA power fencing.')
  params: { names: hanaNames, principals: [vmHana[0].identity.principalId, vmHana[1].identity.principalId] }
}
output hanaCluster object? = fenceHana && enableHa ? {
  sid: toUpper(sapSidLower)
  instance: '00'
  subscription: subscription().subscriptionId
  resource_group: resourceGroup().name
  probe_port: hanaProbePort
  virtual_ip: ilbHana!.properties.frontendIPConfigurations[0].properties.privateIPAddress
  nodes: [
    { hostname: 'hana-${sapSidLower}-0${siteCode}', vm_name: hanaNames[0], address: nicHana[0].properties.ipConfigurations[0].properties.privateIPAddress }
    { hostname: 'hana-${sapSidLower}-1${siteCode}', vm_name: hanaNames[1], address: nicHana[1].properties.ipConfigurations[0].properties.privateIPAddress }
  ]
} : null
