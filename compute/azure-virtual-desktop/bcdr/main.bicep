targetScope = 'subscription'

@description('Primary and secondary descriptors with resourceGroup, location, subnetId and storageAccount.')
param regions object
param desktopGroupId string
param privateFileZoneId string
param logAnalyticsWorkspaceId string
param tags object = {}
var commonTags = union({
  Environment: 'Pilot'
  Workload: 'AzureVirtualDesktop'
  ManagedBy: 'Bicep'
  Owner: 'DesktopOperations'
  CostCenter: 'IT'
  DataClassification: 'Confidential'
}, tags)
param domainName string
param domainGuid string
param storageDnsSuffix string = environment().suffixes.storage

var slots = ['primary', 'secondary']
var sites = toLower(regions.primary.location) != toLower(regions.secondary.location) && toLower(regions.primary.resourceGroup) != toLower(regions.secondary.resourceGroup)
  ? regions
  : fail('Use distinct regions and resource groups for primary and secondary.')
module regional 'regional.bicep' = [for slot in slots: {
  name: 'avd-dr-${slot}'
  scope: resourceGroup(sites[slot].resourceGroup)
  params: {
    slot: slot
    config: sites[slot]
    desktopGroupId: desktopGroupId
    privateFileZoneId: privateFileZoneId
    domainName: domainName
    domainGuid: domainGuid
    tags: commonTags
    logAnalyticsWorkspaceId: logAnalyticsWorkspaceId
  }
}]
var drillSites = toObject(slots, slot => slot, slot => {
  pool: resourceId(subscription().subscriptionId, sites[slot].resourceGroup, 'Microsoft.DesktopVirtualization/hostPools', 'hp-avd-${slot}')
  app: resourceId(subscription().subscriptionId, sites[slot].resourceGroup, 'Microsoft.DesktopVirtualization/applicationGroups', 'dag-avd-${slot}')
  workspace: resourceId(subscription().subscriptionId, sites[slot].resourceGroup, 'Microsoft.DesktopVirtualization/workspaces', 'ws-avd-${slot}')
  share: '\\\\${sites[slot].storageAccount}.file.${storageDnsSuffix}\\profiles'
})
output drill object = union({ groupId: desktopGroupId }, drillSites)
