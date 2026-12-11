type regionalProfile = {
  location: string
  hubCidr: string
  extensionCidr: string
  inboundSubnet: string
  inboundIp: string
  outboundSubnet: string
  operationsCidr: string
  operationsSubnet: string
  workloadCidr: string
  clientSubnet: string
  endpointSubnet: string
  endpointIp: string
  @minLength(3)
  @maxLength(24)
  storageAccount: string
}

type networkProfile = {
  regions: { *: regionalProfile }
  branchDomain: string
  @minLength(1)
  branchDns: string[]
  branchCidr: string
}

param topology networkProfile
param name string = 'vwan-private-dns'
param location string = resourceGroup().location
param tags object = {}

var commonTags = union({
  Environment: 'dev'
  Workload: 'private-link-dns'
  ManagedBy: 'Bicep'
  Owner: 'network-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var regionList = items(topology.regions)
var names = map(regionList, region => toLower(region.value.storageAccount))
var locations = map(regionList, region => toLower(region.value.location))
// Both entry points implement the public Azure Blob DNS forwarding design.
#disable-next-line no-hardcoded-env-urls
var blobSuffix = 'blob.core.windows.net'
var branchSuffix = '.${toLower(topology.branchDomain)}'
var validBranch = endsWith(branchSuffix, '.') && length(branchSuffix) > 2 && !endsWith(branchSuffix, '.${blobSuffix}.') && !endsWith('.${blobSuffix}.', branchSuffix)
var validRegions = length(regionList) >= 1 && length(regionList) <= 2 && length(union(names, names)) == length(names) && length(union(locations, locations)) == length(locations)
var validNames = length(filter(regionList, region => region.value.storageAccount != toLower(region.value.storageAccount) || length(filter(range(0, length(region.value.storageAccount)), i => !contains('abcdefghijklmnopqrstuvwxyz0123456789', substring(region.value.storageAccount, i, 1)))) > 0)) == 0
var valid = validRegions && validBranch && validNames

resource wan 'Microsoft.Network/virtualWans@2023-11-01' = {
  name: valid ? name : fail('Choose distinct regional accounts and locations, and a separate corporate DNS suffix.')
  location: location
  tags: commonTags
  properties: {
    type: 'Standard'
    allowBranchToBranchTraffic: true
  }
}

resource zone 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: 'privatelink.${blobSuffix}'
  location: 'global'
  tags: commonTags
}

@batchSize(1)
module regions '../regional.json' = [for region in regionList: {
  name: 'dns-${region.key}'
  params: {
    regional: region.value
    prefix: '${name}-${region.key}'
    wanId: wan.id
    blobZoneId: zone.id
    branchDomain: topology.branchDomain
    branchDns: topology.branchDns
    clientCidrs: concat([topology.branchCidr],flatten(map(regionList, entry => [entry.value.workloadCidr, entry.value.operationsCidr])))
    blobAccounts: map(regionList, entry => '${entry.value.storageAccount}.${blobSuffix}')
    inboundIps: map(regionList, entry => entry.value.inboundIp)
    tags: commonTags
  }
}]

output branchForwarders object = toObject(regionList, region => region.key, region => region.value.inboundIp)

resource probe 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${name}-read-probe'
  location: location
  tags: commonTags
}
module verification 'probe.bicep' = [for (region, i) in regionList: {
  name: 'probe-${region.key}'
  params: {
    storageName: region.value.storageAccount
    workspaceName: '${name}-${region.key}-logs'
    identityId: probe.id
    principalId: probe.properties.principalId
  }
  dependsOn: [regions[i]]
}]
output probeClientId string = probe.properties.clientId
