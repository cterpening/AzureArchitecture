param name string
param location string
param tags object
param admin { login: string, objectId: string }
param registry { web: string, api: string }
param planId string
param aseId string
param aseDns string
param vnetName string
param endpointSubnetId string
param workspaceId string
var agentsRange = '10.68.4.0/27'
var roles = ['web', 'directory']
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' existing = { name: vnetName }
resource egress 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-expense-agents-${name}'
  location: location
  tags: tags
  sku: {name: 'Standard'}
  properties: {publicIPAllocationMethod: 'Static'}
}
resource nat 'Microsoft.Network/natGateways@2024-05-01' = {
  name: 'nat-expense-agents-${name}'
  location: location
  tags: tags
  sku: {name: 'Standard'}
  properties: {publicIpAddresses: [{id: egress.id}]}
}
resource agents 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  parent: vnet
  name: 'expense-agents'
  properties: {addressPrefix: agentsRange, defaultOutboundAccess: false, natGateway: {id: nat.id}}
}
resource sql 'Microsoft.Sql/servers@2023-08-01' = {
  name: 'expenses-${name}'
  location: location
  tags: tags
  properties: {
    version: '12.0'
    publicNetworkAccess: 'Disabled'
    minimalTlsVersion: '1.2'
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'Group'
      login: !empty(admin.login) && length(admin.objectId) == 36 ? admin.login : fail('Provide a named SQL administrator group and object ID.')
      sid: admin.objectId
      tenantId: tenant().tenantId
      azureADOnlyAuthentication: true
    }
  }
}
resource db 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sql
  name: 'expenses'
  location: location
  tags: tags
  sku: {name: 'Basic', tier: 'Basic'}
}
resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  // This deployment uses the Azure public cloud SQL service endpoint and Private Link DNS suffix.
  #disable-next-line no-hardcoded-env-urls
  name: 'privatelink.database.windows.net'
  location: 'global'
  tags: tags
}
resource link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: zone
  name: 'workload'
  location: 'global'
  tags: tags
  properties: {registrationEnabled: false, virtualNetwork: {id: vnet.id}}
}
resource pe 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-expenses-${name}'
  location: location
  tags: tags
  properties: {
    subnet: {id: endpointSubnetId}
    privateLinkServiceConnections: [{ name: 'sql', properties: {privateLinkServiceId: sql.id, groupIds: ['sqlServer']} }]
  }
}
resource registration 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: pe
  name: 'sql'
  properties: {privateDnsZoneConfigs: [{name: 'sql', properties: {privateDnsZoneId: zone.id}}]}
}
resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: db
  name: 'expenses'
  properties: {workspaceId: workspaceId, logs: [{category: 'Errors', enabled: true}, {category: 'Timeouts', enabled: true}]}
}
resource identities 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [for role in roles: {
  name: 'id-expenses-${role}-${name}'
  location: location
  tags: tags
}]
resource apps 'Microsoft.Web/sites@2024-11-01' = [for (role, i) in roles: {
  name: 'expenses-${role}-${name}'
  location: location
  tags: tags
  kind: 'app,linux'
  identity: {type: 'UserAssigned', userAssignedIdentities: {'${identities[i].id}': {}}}
  properties: {
    serverFarmId: planId
    hostingEnvironmentProfile: {id: aseId}
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      linuxFxVersion: 'NODE|24-lts'
      appCommandLine: 'node server.cjs'
      ipSecurityRestrictionsDefaultAction: 'Deny'
      ipSecurityRestrictions: [{name: 'upstream', action: 'Allow', priority: 100, ipAddress: i == 0 ? '10.68.0.0/24' : '10.68.3.0/24'}]
      scmIpSecurityRestrictionsUseMain: false
      scmIpSecurityRestrictionsDefaultAction: 'Deny'
      scmIpSecurityRestrictions: [{name: 'private-deployment-agents', action: 'Allow', priority: 100, ipAddress: agentsRange}]
      appSettings: concat([
        {name: 'APP_ROLE', value: role}
        {name: 'SQL_SERVER', value: sql.properties.fullyQualifiedDomainName}
        {name: 'SQL_DATABASE', value: db.name}
        {name: 'WEBSITE_RUN_FROM_PACKAGE', value: '1'}
        {name: 'IDENTITY_CLIENT_ID', value: identities[i].properties.clientId}
      ], i == 0 ? [
        {name: 'DIRECTORY_URL', value: 'https://expenses-directory-${name}.${aseDns}'}
        {name: 'API_RESOURCE', value: 'api://${registry.api}'}
      ] : [])
    }
  }
}]
resource ftp 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = [for (role,i) in roles: {
  parent: apps[i]
  name: 'ftp'
  properties: {allow: false}
}]
resource scm 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = [for (role,i) in roles: {
  parent: apps[i]
  name: 'scm'
  properties: {allow: false}
}]
resource auth 'Microsoft.Web/sites/config@2024-11-01' = [for (role,i) in roles: {
  parent: apps[i]
  name: 'authsettingsV2'
  properties: {
    platform: {enabled: true, runtimeVersion: '~1'}
    globalValidation: {requireAuthentication: true, unauthenticatedClientAction: 'Return401', excludedPaths: i == 0 ? ['/health'] : []}
    identityProviders: {
      azureActiveDirectory: {
        enabled: true
        registration: {clientId: i == 0 ? registry.web : registry.api, openIdIssuer: uri(environment().authentication.loginEndpoint, '${tenant().tenantId}/v2.0')}
        validation: {
          allowedAudiences: i == 0 ? ['api://${registry.web}', registry.web] : ['api://${registry.api}', registry.api]
          defaultAuthorizationPolicy: i == 0 ? {} : {allowedApplications: [identities[0].properties.clientId]}
        }
      }
    }
    httpSettings: {requireHttps: true}
  }
}]
output webHost string = apps[0].properties.defaultHostName
output principals object = {web: identities[0].properties.principalId, directory: identities[1].properties.principalId}
