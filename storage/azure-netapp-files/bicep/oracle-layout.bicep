@export()
@sealed()
type sizeAndRate = {
  @minValue(50)
  @maxValue(102400)
  gib: int
  @minValue(1)
  mibps: int
}

@export()
@sealed()
type OracleLayout = {
  @minLength(3)
  @maxLength(8)
  sid: string
  zone: '1' | '2' | '3'
  dbHostIPv4: string
  bootstrapRoot: bool?
  @minValue(4)
  poolSizeTiB: int
  volumes: {
    'ora-data1': sizeAndRate
    'ora-log': sizeAndRate
    'ora-log-mirror': sizeAndRate
    'ora-backup': sizeAndRate
  }
}

param layout OracleLayout
param accountName string
param subnetId string
param location string
param tags object

resource account 'Microsoft.NetApp/netAppAccounts@2025-01-01' existing = { name: accountName }

// Keep the provider's canonical designation order with the data volume first.
var specs = ['ora-data1', 'ora-log', 'ora-log-mirror', 'ora-backup']
var sizes = map(specs, k => layout.volumes[k].gib)
var rates = map(specs, k => layout.volumes[k].mibps)
var validatedSize = reduce(sizes, 0, (total, n) => total + n) <= layout.poolSizeTiB * 1024 && reduce(rates, 0, (total, n) => total + n) <= layout.poolSizeTiB * 64 ? layout.poolSizeTiB : fail('Oracle quotas and throughput must fit the Premium manual pool.')
var host = parseCidr('${layout.dbHostIPv4}/32').network == layout.dbHostIPv4 && !contains(layout.dbHostIPv4, ':') ? '${layout.dbHostIPv4}/32' : fail('Supply one database host IPv4 address.')

resource pool 'Microsoft.NetApp/netAppAccounts/capacityPools@2025-01-01' = {
  parent: account
  name: 'oracle-${toLower(layout.sid)}'
  location: location
  tags: tags
  properties: {
    serviceLevel: 'Premium'
    qosType: 'Manual'
    size: validatedSize * 1099511627776
  }
}

resource group 'Microsoft.NetApp/netAppAccounts/volumeGroups@2025-01-01' = {
  parent: account
  name: 'oracle-${toLower(layout.sid)}'
  location: location
  properties: {
    groupMetaData: {
      applicationType: 'ORACLE'
      applicationIdentifier: toUpper(layout.sid)
      groupDescription: 'Oracle data, redo, mirrored redo and recovery'
    }
    volumes: [for spec in specs: {
      name: '${toLower(layout.sid)}-${spec}'
      zones: [layout.zone]
      tags: tags
      properties: {
        creationToken: '${toLower(layout.sid)}-${spec}'
        volumeSpecName: spec
        capacityPoolResourceId: pool.id
        serviceLevel: 'Premium'
        subnetId: subnetId
        usageThreshold: layout.volumes[spec].gib * 1073741824
        throughputMibps: layout.volumes[spec].mibps
        protocolTypes: ['NFSv3']
        securityStyle: 'unix'
        snapshotDirectoryVisible: false
        exportPolicy: {
          rules: [{
            ruleIndex: 1
            allowedClients: host
            nfsv3: true
            nfsv41: false
            unixReadOnly: false
            unixReadWrite: true
            hasRootAccess: layout.?bootstrapRoot ?? false
          }]
        }
      }
    }]
  }
}
