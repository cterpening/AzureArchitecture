param location string = resourceGroup().location
param subnetId string
@minLength(1)
@maxLength(12)
param prefix string = 'azdc'
@minLength(2)
@maxLength(2)
param addresses string[]
@minLength(1)
param forestDns string[]
param serveDns bool = false
param adminUsername string
@secure()
param adminPassword string
param workspaceId string
param owner string
param costCenter string
param environment string
param dataClassification string = 'Confidential'
var tags = { Environment: environment, Workload: 'domain-replicas', ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }
var ips = addresses[0] != addresses[1] && empty(intersection(addresses, forestDns)) ? addresses : fail('Use two distinct new IPs and existing forest DNS addresses.')
resource cards 'Microsoft.Network/networkInterfaces@2024-05-01' = [for i in range(0,2): {
  name: 'nic-${prefix}${i+1}'
  location: location
  tags: tags
  properties: {
    dnsSettings: { dnsServers: serveDns ? concat([ips[1-i],ips[i]],forestDns) : forestDns }
    ipConfigurations: [{
      name: 'private'
      properties: { subnet: { id: subnetId }, privateIPAllocationMethod: 'Static', privateIPAddress: ips[i] }
    }]
  }
}]
resource disks 'Microsoft.Compute/disks@2024-03-02' = [for i in range(0,2): {
  name: 'ntds-${prefix}${i+1}'
  location: location
  zones: [string(i+1)]
  tags: tags
  sku: { name: 'Premium_LRS' }
  properties: { creationData: { createOption: 'Empty' }, diskSizeGB: 64 }
}]
resource controllers 'Microsoft.Compute/virtualMachines@2024-07-01' = [for i in range(0,2): {
  name: '${prefix}${i+1}'
  location: location
  zones: [string(i+1)]
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v5' }
    osProfile: { computerName: '${prefix}${i+1}', adminUsername: adminUsername, adminPassword: adminPassword }
    storageProfile: {
      imageReference: { publisher: 'MicrosoftWindowsServer', offer: 'WindowsServer', sku: '2022-datacenter-g2', version: 'latest' }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
      dataDisks: [{ lun: 0, name: disks[i].name, createOption: 'Attach', caching: 'None', managedDisk: { id: disks[i].id } }]
    }
    networkProfile: { networkInterfaces: [{ id: cards[i].id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}]
resource metricSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for i in range(0,2): {
  name: 'platform-metrics'
  scope: controllers[i]
  properties: { workspaceId: workspaceId, metrics: [{ category: 'AllMetrics', enabled: true }] }
}]
output clientDnsServers string[] = ips
