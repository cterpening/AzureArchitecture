param account string
param pool string
param location string
param volume string
param delegatedSubnet string
param bootstrapAddress string
param workerCidr string
@allowed(['Standard', 'Premium', 'Ultra'])
param serviceLevel string
param tags object

resource capacity 'Microsoft.NetApp/netAppAccounts/capacityPools@2024-09-01' existing = {
  name: '${account}/${pool}'
}
var allowedWorkers = !endsWith(workerCidr, '/0') && !empty(parseCidr(workerCidr).network) ? workerCidr : fail('Select the bounded worker subnet.')
var adminAddress = !empty(parseCidr('${bootstrapAddress}/32').network) ? bootstrapAddress : fail('Select one bootstrap IPv4 address.')
resource working 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2024-09-01' = {
  parent: capacity
  name: volume
  location: location
  tags: tags
  properties: {
    creationToken: volume
    serviceLevel: serviceLevel
    subnetId: delegatedSubnet
    usageThreshold: 107374182400
    protocolTypes: ['NFSv4.1']
    networkFeatures: 'Standard'
    securityStyle: 'unix'
    unixPermissions: '0775'
    exportPolicy: {
      rules: [
        { ruleIndex: 1, allowedClients: adminAddress, nfsv41: true, unixReadWrite: true, hasRootAccess: true }
        { ruleIndex: 2, allowedClients: allowedWorkers, nfsv41: true, unixReadWrite: true, hasRootAccess: false }
      ]
    }
  }
}
output volumeId string = working.id
