import { BucketSettings } from '../bicep/./object-bucket.bicep'
import { OracleLayout } from '../bicep/oracle-layout.bicep'
import { SqlServerLayout } from '../bicep/sql-server-layout.bicep'
import { TeamcenterFsc } from '../bicep/teamcenter-fsc.bicep'

@description('Optional Windows Teamcenter volume server share and cross-zone recovery volume.')
param teamcenterFsc TeamcenterFsc?

@description('Optional SQL Server SMB shares in an existing AD-connected NetApp account and Premium pool.')
param sqlServerLayout SqlServerLayout?

@description('Optional Oracle volumes in the zone of the database host, with independent quotas and throughput.')
param oracleLayout OracleLayout?

@description('Enable only after the target directory has been populated.')
param objectBucket BucketSettings?

type ProducerExport = {
  clientCidr: string
  bootstrapRoot: bool?
}

@description('Single NFSv3 writer export. Temporary root access is permitted only on a /32 host during setup.')
param producerExport ProducerExport?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var producerPolicy = producerExport == null
  ? (objectBucket == null ? {} : fail('Specify producerExport before publishing an object bucket.'))
  : {
      exportPolicy: {
        rules: [
          {
            ruleIndex: 1
            allowedClients: contains(producerExport!.clientCidr, '.') && !contains(producerExport!.clientCidr, ':') && parseCidr(producerExport!.clientCidr).cidr > 0 && parseCidr(producerExport!.clientCidr).network == first(split(
                producerExport!.clientCidr,
                '/'
              ))
              ? producerExport!.clientCidr
              : fail('Use a network-aligned IPv4 producer CIDR with a nonzero prefix.')
            nfsv3: true
            unixReadWrite: true
            unixReadOnly: false
            hasRootAccess: (producerExport!.?bootstrapRoot ?? false)
              ? (endsWith(producerExport!.clientCidr, '/32') && objectBucket == null
                  ? true
                  : fail('Bootstrap root requires a single /32 host before bucket publication.'))
              : false
          }
        ]
      }
    }

@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'netapp'

@description('Owner tag value.')
param owner string = 'platform-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('VNet address space.')
param addressSpace string = '10.10.0.0/16'

@description('Subnet prefix delegated to Azure NetApp Files.')
param netappSubnetPrefix string = '10.10.1.0/24'

@description('NetApp Files service level.')
@allowed(['Standard', 'Premium', 'Ultra'])
param serviceLevel string = 'Standard'

@description('Capacity pool size in TiB.')
param poolSizeTiB int = 4

@description('Volume quota in GiB.')
param volumeSizeGiB int = 100

var resourceGroupName = 'rg-${workload}-${environment}'
var netappAccountName = 'anf-${workload}-${environment}'
var poolName = 'pool-${workload}-${environment}'
var volumeName = 'vol-${workload}-${environment}'
var vnetName = 'vnet-${workload}-${environment}'
var subnetName = 'snet-netapp-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressSpace
      ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: netappSubnetPrefix
          delegations: [
            {
              name: 'netapp-delegation'
              properties: {
                serviceName: 'Microsoft.Netapp/volumes'
              }
            }
          ]
        }
      }
    ]
  }
}

module netappAccountAvm 'br/public:avm/res/net-app/net-app-account:0.12.5' = {
  name: 'avm-${uniqueString(deployment().name, netappAccountName, 'netappAccount')}'
  params: {
    name: netappAccountName
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource netappAccount 'Microsoft.NetApp/netAppAccounts@2023-05-01' existing = {
  name: netappAccountName
}

resource capacityPool 'Microsoft.NetApp/netAppAccounts/capacityPools@2023-05-01' = {
  parent: netappAccount
  name: poolName
  location: location
  tags: tags
  properties: {
    serviceLevel: serviceLevel
    size: poolSizeTiB * 1099511627776 // TiB in bytes
  }
  dependsOn: [
    netappAccountAvm
  ]
}

resource volume 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2023-05-01' = {
  parent: capacityPool
  name: volumeName
  location: location
  tags: tags
  properties: {
    subnetId: vnet.properties.subnets[0].id
    usageThreshold: volumeSizeGiB * 1073741824 // GiB in bytes
    protocolTypes: [
      'NFSv3'
    ]
    creationToken: volumeName
    serviceLevel: serviceLevel
    ...producerPolicy
  }
}

module oracleVolumes '../bicep/oracle-layout.bicep' = if (oracleLayout != null) {
  name: 'oracle-volumes-${uniqueString(netappAccount.id, oracleLayout!.sid)}'
  params: {
    layout: oracleLayout!
    accountName: netappAccount.name
    subnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnet.name, subnetName)
    location: location
    tags: tags
  }
  dependsOn: [
    netappAccountAvm
  ]
}

module sqlServerShares '../bicep/sql-server-layout.bicep' = if (sqlServerLayout != null) {
  scope: resourceGroup(sqlServerLayout!.resourceGroup)
  name: 'sql-smb-${uniqueString(sqlServerLayout!.account, sqlServerLayout!.pool, sqlServerLayout!.prefix)}'
  params: { layout: sqlServerLayout!, tags: tags }
}
output sqlServerVolumeIds object = sqlServerLayout == null ? {} : sqlServerShares!.outputs.volumeIds

module fscFiles '../bicep/teamcenter-fsc.bicep' = if (teamcenterFsc != null) {
  scope: resourceGroup(teamcenterFsc!.resourceGroup)
  name: 'fsc-${uniqueString(teamcenterFsc!.account, teamcenterFsc!.prefix)}'
  params: { settings: teamcenterFsc!, tags: tags }
}
output teamcenterFscVolumeIds object = teamcenterFsc == null ? {} : fscFiles!.outputs.volumeIds

output resourceGroupName string = resourceGroupName
output netappAccountName string = netappAccount.name
output capacityPoolName string = capacityPool.name
output volumeName string = volume.name
output vnetId string = vnet.id

module publishBucket '../bicep/./object-bucket.bicep' = if (objectBucket != null) {
  name: 'publish-netapp-bucket'
  params: {
    settings: objectBucket!
    accountName: netappAccount.name
    poolName: capacityPool.name
    volumeName: volume.name
  }
  dependsOn: [
    netappAccountAvm
  ]
}

output objectShortcutContract object? = objectBucket == null
  ? null
  : {
      kind: 'netappS3'
      tenantId: tenant().tenantId
      workspaceId: objectBucket!.fabricWorkspaceId
      gatewayId: objectBucket!.fabricGatewayId
      endpoint: 'https://${objectBucket!.fqdn}'
      bucket: objectBucket!.name
    }
import { AixCaseReader } from '../bicep/aix-case-reader.bicep'

@description('Optional private RHEL 9 reader and NFS case document archive for an AIX migration.')
param aixCaseReader AixCaseReader?

module caseReader '../bicep/aix-case-reader.bicep' = if (aixCaseReader != null) {
  name: 'aix-case-reader'
  params: {
    settings: aixCaseReader!
    accountName: netappAccount.name
    poolName: capacityPool.name
    netappSubnetId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnet.name, subnetName)
    serviceLevel: serviceLevel
    quotaGiB: volumeSizeGiB
    location: location
    tags: tags
  }
}
output aixReaderPrincipalId string? = aixCaseReader == null ? null : caseReader!.outputs.principalId
