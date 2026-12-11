targetScope = 'subscription'

@sealed()
type site = {
  resourceGroup: string
  account: string
  pool: string
  location: string
  subnetId: string
}

param primary site
param secondary site
@minLength(1)
@maxLength(40)
param shareName string = 'enterprise'
@minValue(100)
param quotaGiB int = 100
param replicationSchedule '10minutes' | 'hourly' | 'daily' = '10minutes'
param tags object = {}
param logAnalyticsWorkspaceId string?

var volumeTags = union({
  Environment: 'dev'
  Workload: shareName
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'CC-000'
  DataClassification: 'Internal'
}, tags)

module source 'volume.bicep' = {
  scope: resourceGroup(primary.resourceGroup)
  name: 'anf-source-${uniqueString(primary.account, primary.pool, shareName)}'
  params: {
    account: primary.account
    pool: primary.pool
    volume: '${shareName}-primary'
    location: primary.location
    subnetId: primary.subnetId
    tags: volumeTags
    logAnalyticsWorkspaceId: logAnalyticsWorkspaceId
    quotaGiB: quotaGiB
  }
}

module destination 'volume.bicep' = {
  scope: resourceGroup(secondary.resourceGroup)
  name: 'anf-replica-${uniqueString(secondary.account, secondary.pool, shareName)}'
  params: {
    account: secondary.account
    pool: secondary.pool
    volume: '${shareName}-secondary'
    location: secondary.location
    subnetId: secondary.subnetId
    tags: volumeTags
    logAnalyticsWorkspaceId: logAnalyticsWorkspaceId
    quotaGiB: quotaGiB
    replica: {
      sourceId: source.outputs.volumeId
      schedule: replicationSchedule
    }
  }
}

output volumeIds object = {
  primary: source.outputs.volumeId
  secondary: destination.outputs.volumeId
}
