targetScope = 'subscription'

import { siteConfig } from './types.bicep'
param site siteConfig
param tags object = {}

var vnet = split(site.vnet_id, '/')
var hub = split(site.hub_id, '/')
var commonTags = union({
  Environment: site.tier
  Workload: 'SAP-${site.sid}'
  ManagedBy: 'Bicep'
  Owner: 'SAP Basis'
  CostCenter: 'EnterpriseApps'
  DataClassification: 'Confidential'
}, tags)

var crossSubscription = toLower(vnet[2]) != toLower(hub[2]) && toLower(subscription().subscriptionId) == toLower(vnet[2])
var partnerOnly = (contains(['production', 'recovery'], site.tier) == (site.?peer_id != null)) && (site.?peer_id == null || (toLower(split(site.peer_id!, '/')[2]) == toLower(vnet[2]) && toLower(site.peer_id!) != toLower(site.vnet_id)))
var recoveryOnly = ((site.tier == 'recovery') == (site.?replication_source != null)) && (site.?replication_source == null || toLower(site.replication_source!.location) != toLower(site.location))

module hubLink 'peering.bicep' = {
  scope: resourceGroup(hub[2], hub[4])
  name: crossSubscription && partnerOnly && recoveryOnly ? 'sap-hub-${uniqueString(site.vnet_id)}' : fail('Check the subscription scopes and the production/recovery pairing.')
  params: {
    vnetName: hub[8]
    peeringName: 'to-${vnet[8]}'
    remoteId: site.vnet_id
    mode: 'hub'
  }
}
module spokeLink 'peering.bicep' = {
  scope: resourceGroup(vnet[2], vnet[4])
  name: 'sap-spoke-link'
  dependsOn: [hubLink]
  params: {
    vnetName: vnet[8]
    peeringName: 'to-${hub[8]}'
    remoteId: site.hub_id
    mode: 'spoke'
  }
}
module recoveryLink 'peering.bicep' = if (site.?peer_id != null) {
  scope: resourceGroup(vnet[2], vnet[4])
  name: 'sap-recovery-link'
  dependsOn: [spokeLink]
  params: {
    vnetName: vnet[8]
    peeringName: 'to-sap-database-partner'
    remoteId: site.peer_id!
    mode: 'recovery'
  }
}
module storage 'sapmnt.bicep' = {
  scope: resourceGroup(vnet[2], vnet[4])
  name: 'sap-shared-files'
  params: {
    site: site
    tags: commonTags
  }
}
output volumeId string = storage.outputs.volumeId
