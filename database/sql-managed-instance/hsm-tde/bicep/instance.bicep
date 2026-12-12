param name string
param location string
param subnetId string
param identityId string
param activeUri string
param adminName string
param adminId string
param tags object
param dnsPartner string = ''

resource instance 'Microsoft.Sql/managedInstances@2025-01-01' = {
  name: name
  location: location
  tags: tags
  sku: { name: 'BC_Gen5', tier: 'BusinessCritical', family: 'Gen5', capacity: 8 }
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identityId}': {} } }
  properties: {
    subnetId: subnetId
    primaryUserAssignedIdentityId: identityId
    keyId: activeUri
    ...(!empty(dnsPartner) ? { dnsZonePartner: dnsPartner } : {})
    zoneRedundant: true
    publicDataEndpointEnabled: false
    licenseType: 'LicenseIncluded'
    vCores: 8
    storageSizeInGB: 256
    administrators: { administratorType: 'ActiveDirectory', principalType: 'Group', login: adminName, sid: adminId, tenantId: tenant().tenantId, azureADOnlyAuthentication: true }
  }
}
