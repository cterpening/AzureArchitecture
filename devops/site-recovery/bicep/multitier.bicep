param locationPrimary string
param locationSecondary string
param vaultName string
param primaryFabric string
param secondaryFabric string
param primaryContainer string
param environment string
param tags object
param dnsLabel string
param primaryHost string
param secondaryHost string
@minLength(1)
param dataItems string[]
@minLength(1)
param businessItems string[]
@minLength(1)
param webItems string[]

resource vault 'Microsoft.RecoveryServices/vaults@2023-04-01' existing = { name: vaultName }
var primaryFabricId = resourceId('Microsoft.RecoveryServices/vaults/replicationFabrics', vault.name, primaryFabric)
var protectedItems = '${primaryFabricId}/replicationProtectionContainers/${primaryContainer}/replicationProtectedItems'
var allItems = concat(dataItems, businessItems, webItems)
var uniqueItems = length(union(allItems, [])) == length(allItems)
var regionsDistinct = toLower(locationPrimary) != toLower(locationSecondary) && toLower(primaryHost) != toLower(secondaryHost)
var verifiedLabel = regionsDistinct && uniqueItems ? dnsLabel : fail('Use two independent regions and endpoints and distinct members in every boot group.')
var verifyData = {
  actionName: 'Verify-data-before-opening-app'
  failoverDirections: ['PrimaryToRecovery', 'RecoveryToPrimary']
  failoverTypes: ['PlannedFailover', 'UnplannedFailover', 'TestFailover']
  customDetails: {
    instanceType: 'ManualActionDetails'
    description: 'Fence the former writer (use an isolated network for test failover). Run the recovery watermark and writable-transaction check on the target database before resuming.'
  }
}
var boots = [for (items, i) in [dataItems, businessItems, webItems]: {
  groupType: 'Boot'
  replicationProtectedItems: map(items, item => { id: '${protectedItems}/${item}' })
  startGroupActions: []
  endGroupActions: i == 0 ? [verifyData] : []
}]
resource plan 'Microsoft.RecoveryServices/vaults/replicationRecoveryPlans@2023-04-01' = {
  parent: vault
  name: 'regional-app-${environment}'
  properties: {
    primaryFabricId: primaryFabricId
    recoveryFabricId: resourceId('Microsoft.RecoveryServices/vaults/replicationFabrics', vault.name, secondaryFabric)
    groups: concat([
      { groupType: 'Shutdown', replicationProtectedItems: [], startGroupActions: [], endGroupActions: [] }
      { groupType: 'Failover', replicationProtectedItems: [], startGroupActions: [], endGroupActions: [] }
    ], boots)
  }
}
var endpoints = [
  { name: 'primary', target: primaryHost, priority: 1 }
  { name: 'secondary', target: secondaryHost, priority: 2 }
]
resource traffic 'Microsoft.Network/trafficmanagerprofiles@2022-04-01' = {
  name: 'tm-asr-${environment}'
  location: 'global'
  tags: tags
  properties: {
    profileStatus: 'Enabled'
    trafficRoutingMethod: 'Priority'
    dnsConfig: { relativeName: verifiedLabel, ttl: 30 }
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: '/ready'
      intervalInSeconds: 30
      timeoutInSeconds: 10
      toleratedNumberOfFailures: 3
      expectedStatusCodeRanges: [{ min: 200, max: 200 }]
    }
  }
}
resource regionalEndpoints 'Microsoft.Network/trafficmanagerprofiles/externalEndpoints@2022-04-01' = [for ep in endpoints: {
  name: ep.name
  parent: traffic
  properties: {
    endpointStatus: 'Enabled'
    target: ep.target
    priority: ep.priority
  }
}]
