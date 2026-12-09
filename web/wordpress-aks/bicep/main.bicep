@minLength(3)
@maxLength(15)
param namePrefix string
param vaultName string
param privateEndpointSubnetId string
param aksOidcIssuerUrl string
@secure()
param mysqlAdminPassword string
param owner string
param costCenter string
param location string = resourceGroup().location
param existingMysqlDnsZoneId string = ''
param enableDatabaseHa bool = false
@minValue(1)
@maxValue(35)
param backupRetentionDays int = 7
param logAnalyticsWorkspaceId string = ''
param environmentName string = 'dev'
param dataClassification string = 'Internal'
param tags object = {}

var labels = union(tags, {
  Workload: 'WordPress-AKS'
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  Environment: environmentName
  DataClassification: dataClassification
})
var segments = split(privateEndpointSubnetId, '/')
var vnetId = join(take(segments, length(segments) - 2), '/')
resource mysql 'Microsoft.DBforMySQL/flexibleServers@2024-12-30' = {
  name: 'mysql-${namePrefix}'
  location: location
  tags: labels
  sku: { name: 'Standard_D2ds_v4', tier: 'GeneralPurpose' }
  properties: {
    administratorLogin: 'wpbootstrap'
    administratorLoginPassword: mysqlAdminPassword
    version: '8.4'
    network: { publicNetworkAccess: 'Disabled' }
    backup: { backupRetentionDays: backupRetentionDays, geoRedundantBackup: 'Disabled' }
    highAvailability: { mode: enableDatabaseHa ? 'SameZone' : 'Disabled' }
    storage: { storageSizeGB: 32 }
  }
}
resource database 'Microsoft.DBforMySQL/flexibleServers/databases@2024-12-30' = {
  parent: mysql
  name: 'wordpress'
  properties: { charset: 'utf8mb4', collation: 'utf8mb4_unicode_ci' }
}
resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = if (empty(existingMysqlDnsZoneId)) {
  name: 'privatelink.mysql.database.azure.com'
  location: 'global'
  tags: labels
}
resource link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = if (empty(existingMysqlDnsZoneId)) {
  name: 'link-${namePrefix}'
  parent: zone
  location: 'global'
  tags: labels
  properties: { registrationEnabled: false, virtualNetwork: { id: vnetId } }
}
resource endpoint 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${namePrefix}-mysql'
  location: location
  tags: labels
  properties: {
    subnet: { id: privateEndpointSubnetId }
    privateLinkServiceConnections: [{
      name: 'mysql'
      properties: { privateLinkServiceId: mysql.id, groupIds: ['mysqlServer'] }
    }]
  }
}
resource dns 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: endpoint
  name: 'default'
  properties: { privateDnsZoneConfigs: [{ name: 'mysql', properties: { privateDnsZoneId: empty(existingMysqlDnsZoneId) ? zone!.id : existingMysqlDnsZoneId } }] }
}
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${namePrefix}'
  location: location
  tags: labels
}
resource binding 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: identity
  name: 'wordpress'
  properties: {
    audiences: ['api://AzureADTokenExchange']
    issuer: aksOidcIssuerUrl
    subject: 'system:serviceaccount:wordpress:wordpress'
  }
}
module access './secret-access.bicep' = {
  name: 'wordpress-aks-secrets'
  params: { vaultName: vaultName, principalId: identity.properties.principalId }
}
resource diagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: 'wordpress-mysql'
  scope: mysql
  properties: { workspaceId: logAnalyticsWorkspaceId, metrics: [{ category: 'AllMetrics', enabled: true }] }
}
output workload object = {
  mysqlHost: mysql.properties.fullyQualifiedDomainName
  clientId: identity.properties.clientId
  tenantId: tenant().tenantId
  vaultName: vaultName
}
