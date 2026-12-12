@export()
@sealed()
type AixCaseReader = {
  appSubnetId: string
  readerIPv4: string
  importerIPv4: string
  bootstrapImporterRoot: bool?
  sshPublicKey: string
  imageVersion: string
}

param settings AixCaseReader
param adminUsername string = 'caseadmin'
param accountName string
param poolName string
param netappSubnetId string
param serviceLevel string
param quotaGiB int
param location string
param tags object

var hosts = [settings.importerIPv4, settings.readerIPv4]
var validHosts = settings.readerIPv4 != settings.importerIPv4 && reduce(hosts, true, (valid, ip) => valid && !contains(ip, ':') && parseCidr('${ip}/32').network == ip)
var parts = split(settings.imageVersion, '.')
var validVersion = length(parts) == 3 && parts[0] == '9' && reduce(parts, true, (valid, n) => valid && length(n) > 0 && reduce(range(0, length(n)), true, (digits, i) => digits && contains('0123456789', substring(n, i, 1))))

resource documents 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01' = {
  name: '${accountName}/${poolName}/case-documents'
  location: location
  tags: tags
  properties: {
    creationToken: 'case-documents'
    subnetId: netappSubnetId
    usageThreshold: quotaGiB * 1073741824
    serviceLevel: serviceLevel
    securityStyle: 'unix'
    protocolTypes: ['NFSv3']
    exportPolicy: {
      rules: [for (host, index) in hosts: {
        ruleIndex: index + 1
        allowedClients: validHosts ? '${host}/32' : fail('Supply distinct IPv4 hosts.')
        nfsv3: true
        unixReadWrite: index == 0
        unixReadOnly: index == 1
        hasRootAccess: index == 0 && (settings.?bootstrapImporterRoot ?? false)
      }]
    }
  }
}

resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-case-reader'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [{
      name: 'private'
      properties: {
        subnet: { id: settings.appSubnetId }
        privateIPAddress: settings.readerIPv4
        privateIPAllocationMethod: 'Static'
      }
    }]
  }
}

resource reader 'Microsoft.Compute/virtualMachines@2024-11-01' = {
  name: 'case-reader'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v5' }
    storageProfile: {
      imageReference: {
        publisher: 'RedHat'
        offer: 'RHEL'
        sku: '9-lvm-gen2'
        version: validVersion ? settings.imageVersion : fail('Supply an exact RHEL 9 image version.')
      }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
    }
    osProfile: {
      computerName: 'case-reader'
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: settings.sshPublicKey }] }
      }
    }
    networkProfile: { networkInterfaces: [{ id: nic.id }] }
    securityProfile: { securityType: 'TrustedLaunch', uefiSettings: { secureBootEnabled: true, vTpmEnabled: true } }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}
output principalId string = reader.identity.principalId
