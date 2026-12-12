type regional = {
  name: string
  location: string
  sql_subnet_id: string
  pe_subnet_id: string
  dns_zone_id: string
}
param settings {
  hsm_group: string
  hsm: string
  key_name: string
  versions: string[]
  bootstrap_version: string
  active_version: string
  failover_group: string
  workspace_id: string
  entra_admin_name: string
  entra_admin_id: string
  primary: regional
  secondary: regional
}
@description('Release SQL after the security owner has activated and extended the pool, granted key access and verified the private network.')
param release bool = false
var sites = [settings.primary, settings.secondary]
var tags = { Environment: 'prod', Workload: 'sql-managed-instance-tde', ManagedBy: 'Bicep', Owner: 'database-team', CostCenter: 'data-platform', DataClassification: 'Confidential' }
var hsmId = resourceId(settings.hsm_group, 'Microsoft.KeyVault/managedHSMs', settings.hsm)
var keyUri = 'https://${settings.hsm}.managedhsm.azure.net/keys/${settings.key_name}'
var keyPrefix = '${settings.hsm}_${settings.key_name}_'
var registered = contains(settings.versions, settings.bootstrap_version) && contains(settings.versions, settings.active_version) && length(union(settings.versions, [])) == length(settings.versions)
var keyNameValid = length(settings.key_name) > 0 && length(settings.key_name) <= 127 && reduce(range(0, length(settings.key_name)), true, (ok, i) => ok && contains('abcdefghijklmnopqrstuvwxyz0123456789-', toLower(substring(settings.key_name, i, 1))))
var versionsValid = reduce(settings.versions, true, (valid, version) => valid && length(version) == 32 && reduce(range(0, length(version)), true, (ok, index) => ok && contains('0123456789abcdef', substring(version, index, 1))))
var subnets = map([settings.primary.sql_subnet_id, settings.primary.pe_subnet_id, settings.secondary.sql_subnet_id, settings.secondary.pe_subnet_id], id => toLower(id))
var networkValid = toLower(settings.primary.location) != toLower(settings.secondary.location) && toLower(settings.primary.name) != toLower(settings.secondary.name) && toLower(settings.primary.dns_zone_id) != toLower(settings.secondary.dns_zone_id) && length(union(subnets, [])) == 4 && reduce(sites, true, (valid, site) => valid && endsWith(toLower(site.dns_zone_id), '/privatednszones/privatelink.managedhsm.azure.net'))
resource identities 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [for site in sites: {
  name: '${site.name}-tde'
  location: (registered && keyNameValid && versionsValid && networkValid) ? site.location : fail('Supply distinct regional networks and DNS zones and retain the bootstrap and active 32-character Managed HSM key versions.')
  tags: tags
}]
resource endpoints 'Microsoft.Network/privateEndpoints@2024-05-01' = [for site in sites: {
  name: '${site.name}-hsm-pe'
  location: site.location
  tags: tags
  properties: {
    subnet: { id: site.pe_subnet_id }
    privateLinkServiceConnections: [{ name: 'managedhsm', properties: { privateLinkServiceId: hsmId, groupIds: ['managedhsm'] } }]
  }
}]
resource zones 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = [for (site, i) in sites: {
  name: 'regional'
  parent: endpoints[i]
  properties: { privateDnsZoneConfigs: [{ name: 'hsm', properties: { privateDnsZoneId: site.dns_zone_id } }] }
}]
module audit 'audit.bicep' = {
  name: '${settings.failover_group}-hsm-audit'
  scope: resourceGroup(settings.hsm_group)
  params: { hsmName: settings.hsm, workspaceId: settings.workspace_id }
}
module primary 'instance.bicep' = if (release) {
  name: '${settings.primary.name}-instance'
  params: {
    name: settings.primary.name, location: settings.primary.location, subnetId: settings.primary.sql_subnet_id
    identityId: identities[0].id, activeUri: '${keyUri}/${settings.active_version}'
    adminName: settings.entra_admin_name, adminId: settings.entra_admin_id, tags: tags
  }
  dependsOn: [zones]
}
module secondary 'instance.bicep' = if (release) {
  name: '${settings.secondary.name}-instance'
  params: {
    name: settings.secondary.name, location: settings.secondary.location, subnetId: settings.secondary.sql_subnet_id
    identityId: identities[1].id, activeUri: '${keyUri}/${settings.active_version}'
    adminName: settings.entra_admin_name, adminId: settings.entra_admin_id, tags: tags
    dnsPartner: resourceId('Microsoft.Sql/managedInstances', settings.primary.name)
  }
  dependsOn: [primary]
}
module registrations 'keys.bicep' = [for site in sites: if (release) {
  name: '${site.name}-tde-keys'
  params: { instanceName: site.name, versions: settings.versions, keyPrefix: keyPrefix, keyUri: keyUri }
  dependsOn: [primary, secondary]
}]
resource protectors 'Microsoft.Sql/managedInstances/encryptionProtector@2025-01-01' = [for site in sites: if (release) {
  name: '${site.name}/current'
  properties: { serverKeyType: 'AzureKeyVault', serverKeyName: '${keyPrefix}${settings.active_version}', autoRotationEnabled: false }
  dependsOn: [registrations]
}]
resource failover 'Microsoft.Sql/locations/instanceFailoverGroups@2025-01-01' = if (release) {
  name: '${settings.primary.location}/${settings.failover_group}'
  properties: {
    managedInstancePairs: [{ primaryManagedInstanceId: resourceId('Microsoft.Sql/managedInstances', settings.primary.name), partnerManagedInstanceId: resourceId('Microsoft.Sql/managedInstances', settings.secondary.name) }]
    partnerRegions: [{ location: settings.secondary.location }]
    readWriteEndpoint: { failoverPolicy: 'Manual' }
  }
  dependsOn: [protectors]
}
output hsmPrincipals object = { primary: identities[0].properties.principalId, secondary: identities[1].properties.principalId }
