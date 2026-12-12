@minLength(6)
@maxLength(16)
param name string
param location string = 'eastus2'
param listenerHost string
param certificateIdentityId string
param certificateSecretUri string
type authApplications = { web: string, api: string }
param appRegistrations authApplications
param tags object = {}
@description('Enable single-region zone redundancy and the private Azure Managed Redis cache.')
param highAvailability bool = false
@description('Enable the private expenses workload with this Microsoft Entra SQL administrator group.')
param expenseSqlAdmin {login: string, objectId: string}?
var zones = highAvailability ? ['1', '2', '3'] : null
var resourceTags = union({
  Environment: 'dev'
  Workload: 'enterprise-ase'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var roles = ['web', 'api']
var networks = [
  { name: 'gateway', range: '10.68.0.0/24' }
  { name: 'AzureFirewallSubnet', range: '10.68.1.0/26' }
  { name: 'endpoints', range: '10.68.2.0/24' }
]
var appRange = '10.68.3.0/24'
var command = 'printf \'%s\' "$APP_SOURCE_B64" | base64 -d > /tmp/enterprise.cjs && exec node /tmp/enterprise.cjs'
// Match the public Azure ASE and Cosmos DNS suffixes used by this deployment.
#disable-next-line no-hardcoded-env-urls
var validSecret = startsWith(certificateSecretUri, 'https://') && endsWith(split(certificateSecretUri, '/')[?2] ?? '', '.vault.azure.net') && (split(certificateSecretUri, '/')[?3] ?? '') == 'secrets' && !empty(split(certificateSecretUri, '/')[?4] ?? '') && (length(split(certificateSecretUri, '/')) == 5 || (endsWith(certificateSecretUri, '/') && length(split(certificateSecretUri, '/')) == 6))
var gatewayName = 'gw-${name}'
var gatewayId = resourceId('Microsoft.Network/applicationGateways', gatewayName)
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${name}'
  location: location
  tags: resourceTags
  properties: { addressSpace: { addressPrefixes: ['10.68.0.0/16'] } }
}
@batchSize(1)
resource network 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = [for n in networks: {
  name: n.name
  parent: vnet
  properties: { addressPrefix: n.range }
}]
resource publicIps 'Microsoft.Network/publicIPAddresses@2024-05-01' = [for role in ['gateway', 'firewall']: {
  zones: zones
  name: 'pip-${role}-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}]
resource firewall 'Microsoft.Network/azureFirewalls@2024-05-01' = {
  zones: zones
  name: 'fw-${name}'
  location: location
  tags: resourceTags
  properties: {
    sku: { name: 'AZFW_VNet', tier: 'Standard' }
    ipConfigurations: [{ name: 'egress', properties: { subnet: { id: network[1].id }, publicIPAddress: { id: publicIps[1].id } } }]
    networkRuleCollections: [{
      name: 'managed-authentication'
      properties: {
        priority: 200
        action: { type: 'Allow' }
        rules: [{ name: 'entra-https', protocols: ['TCP'], sourceAddresses: [appRange], destinationAddresses: ['AzureActiveDirectory'], destinationPorts: ['443'] }]
      }
    }]
  }
}
resource rt 'Microsoft.Network/routeTables@2024-05-01' = {
  name: 'rt-${name}'
  location: location
  tags: resourceTags
  properties: { routes: [{ name: 'inspected-egress', properties: { addressPrefix: '0.0.0.0/0', nextHopType: 'VirtualAppliance', nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress } }] }
}
resource appSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-05-01' = {
  name: 'apps'
  parent: vnet
  properties: {
    addressPrefix: appRange
    routeTable: { id: rt.id }
    delegations: [{ name: 'ase', properties: { serviceName: 'Microsoft.Web/hostingEnvironments' } }]
  }
  dependsOn: [network]
}
resource ase 'Microsoft.Web/hostingEnvironments@2024-11-01' = {
  name: 'ase-${name}'
  location: location
  tags: resourceTags
  kind: 'ASEV3'
  properties: { internalLoadBalancingMode: 'Web, Publishing', virtualNetwork: { id: appSubnet.id }, zoneRedundant: highAvailability }
}
resource aseZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: '${ase.name}.appserviceenvironment.net'
  location: 'global'
  tags: resourceTags
}
resource aseRecords 'Microsoft.Network/privateDnsZones/A@2024-06-01' = [for record in ['*', '@', '*.scm']: {
  name: record
  parent: aseZone
  properties: { ttl: 60, aRecords: map(ase.properties.networkingConfiguration.properties.internalInboundIpAddresses, addr => { ipv4Address: addr }) }
}]
resource aseLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  name: 'workload'
  parent: aseZone
  location: 'global'
  tags: resourceTags
  properties: { registrationEnabled: false, virtualNetwork: { id: vnet.id } }
}
resource plan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name: 'plan-${name}'
  location: location
  tags: resourceTags
  kind: 'linux'
  sku: { name: 'I1v2', tier: 'IsolatedV2', capacity: highAvailability ? 3 : 2 }
  properties: { reserved: true, hostingEnvironmentProfile: { id: ase.id }, zoneRedundant: highAvailability }
}
resource identities 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [for role in roles: {
  name: 'id-${name}-${role}'
  location: location
  tags: resourceTags
}]
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' = {
  name: 'db-${name}'
  location: location
  tags: resourceTags
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    publicNetworkAccess: 'Disabled'
    disableLocalAuth: true
    disableKeyBasedMetadataWriteAccess: true
    minimalTlsVersion: 'Tls12'
    consistencyPolicy: { defaultConsistencyLevel: 'Session' }
    locations: [{ locationName: location, failoverPriority: 0, isZoneRedundant: highAvailability }]
  }
}
resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' = {
  parent: cosmos
  name: 'catalog'
  properties: { resource: { id: 'catalog' } }
}
resource items 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = {
  parent: db
  name: 'items'
  properties: { resource: { id: 'items', partitionKey: { kind: 'Hash', paths: ['/partition'], version: 2 } }, options: { throughput: 400 } }
}
resource reader 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = {
  parent: cosmos
  name: guid(cosmos.id, items.id, identities[1].id, 'read')
  properties: {
    roleDefinitionId: '${cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000001'
    scope: '${cosmos.id}/dbs/${db.name}/colls/${items.name}'
    principalId: identities[1].properties.principalId
  }
}
resource cosmosZone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: 'privatelink.documents.azure.com'
  location: 'global'
  tags: resourceTags
}
resource cosmosLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  name: 'workload'
  parent: cosmosZone
  location: 'global'
  tags: resourceTags
  properties: { registrationEnabled: false, virtualNetwork: { id: vnet.id } }
}
resource pe 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${name}'
  location: location
  tags: resourceTags
  properties: {
    subnet: { id: network[2].id }
    privateLinkServiceConnections: [{ name: 'sql-api', properties: { privateLinkServiceId: cosmos.id, groupIds: ['Sql'] } }]
  }
}
resource registration 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: pe
  name: 'private'
  properties: { privateDnsZoneConfigs: [{ name: 'sql', properties: { privateDnsZoneId: cosmosZone.id } }] }
}
resource apps 'Microsoft.Web/sites@2024-11-01' = [for (role, i) in roles: {
  name: !empty(appRegistrations.web) && !empty(appRegistrations.api) && appRegistrations.web != appRegistrations.api ? '${role}-${name}' : fail('Provide distinct web and API Entra registrations.')
  location: location
  tags: resourceTags
  kind: 'app,linux'
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identities[i].id}': {} } }
  properties: {
    serverFarmId: plan.id
    hostingEnvironmentProfile: { id: ase.id }
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'NODE|24-lts'
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      appCommandLine: i == 0 && highAvailability ? 'printf \'%s\' "$CACHE_SOURCE_B64" | base64 -d > /tmp/cache.cjs && ${command}' : command
      ipSecurityRestrictionsDefaultAction: 'Deny'
      scmIpSecurityRestrictionsUseMain: true
      ipSecurityRestrictions: [{ name: 'upstream', action: 'Allow', priority: 100, ipAddress: i == 0 ? networks[0].range : appRange }]
      appSettings: concat([
        { name: 'APP_ROLE', value: role }
        { name: 'APP_SOURCE_B64', value: loadFileAsBase64('../app.cjs') }
        { name: 'IDENTITY_CLIENT_ID', value: identities[i].properties.clientId }
      ], i == 0 ? [
        { name: 'API_RESOURCE', value: 'api://${appRegistrations.api}' }
        { name: 'API_URL', value: 'https://api-${name}.${aseZone.name}' }
      ] : [{ name: 'COSMOS_URL', value: cosmos.properties.documentEndpoint }], i == 0 && highAvailability ? [
        { name: 'CACHE_SOURCE_B64', value: loadFileAsBase64('../cache.cjs') }
        { name: 'REDIS_HOST', value: cache!.properties.hostName }
        { name: 'IDENTITY_PRINCIPAL_ID', value: identities[0].properties.principalId }
      ] : [])
    }
  }
}]
resource auth 'Microsoft.Web/sites/config@2024-11-01' = [for (role, i) in roles: {
  parent: apps[i]
  name: 'authsettingsV2'
  properties: {
    platform: { enabled: true, runtimeVersion: '~1' }
    globalValidation: { requireAuthentication: true, unauthenticatedClientAction: 'Return401', excludedPaths: i == 0 ? ['/health'] : [] }
    httpSettings: { requireHttps: true }
    identityProviders: {
      azureActiveDirectory: {
        enabled: true
        registration: { clientId: appRegistrations[role], openIdIssuer: uri(environment().authentication.loginEndpoint, '${tenant().tenantId}/v2.0') }
        validation: {
          allowedAudiences: ['api://${appRegistrations[role]}', appRegistrations[role]]
          defaultAuthorizationPolicy: i == 1 ? { allowedApplications: [identities[0].properties.clientId] } : {}
        }
      }
    }
  }
}]
resource ftp 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = [for (role, i) in roles: {
  parent: apps[i]
  name: 'ftp'
  properties: { allow: false }
}]
resource scm 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = [for (role, i) in roles: {
  parent: apps[i]
  name: 'scm'
  properties: { allow: false }
}]
module expenses './expenses.bicep' = if (expenseSqlAdmin != null) {
  name: 'secure-expenses'
  params: {
    name: name
    location: location
    tags: resourceTags
    admin: expenseSqlAdmin!
    registry: appRegistrations
    planId: plan.id
    aseId: ase.id
    aseDns: aseZone.name
    vnetName: vnet.name
    endpointSubnetId: network[2].id
    workspaceId: workspace.id
  }
}
resource waf 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' = {
  name: 'waf-${name}'
  location: location
  tags: resourceTags
  properties: {
    policySettings: { state: 'Enabled', mode: 'Prevention' }
    managedRules: { managedRuleSets: [{ ruleSetType: 'OWASP', ruleSetVersion: '3.2' }] }
  }
}
resource gw 'Microsoft.Network/applicationGateways@2024-05-01' = {
  zones: zones
  name: gatewayName
  location: location
  tags: resourceTags
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${certificateIdentityId}': {} } }
  properties: {
    firewallPolicy: { id: waf.id }
    sku: { name: 'WAF_v2', tier: 'WAF_v2' }
    autoscaleConfiguration: { minCapacity: 2, maxCapacity: 10 }
    sslCertificates: [{ name: 'listener', properties: { keyVaultSecretId: validSecret ? certificateSecretUri : fail('Use a versionless Key Vault HTTPS secret URI.') } }]
    gatewayIPConfigurations: [{ name: 'gateway', properties: { subnet: { id: '${vnet.id}/subnets/gateway' } } }]
    frontendIPConfigurations: [{ name: 'public', properties: { publicIPAddress: { id: publicIps[0].id } } }]
    frontendPorts: [{ name: 'tls', properties: { port: 443 } }]
    httpListeners: [{
      name: 'https'
      properties: {
        frontendIPConfiguration: { id: '${gatewayId}/frontendIPConfigurations/public' }
        frontendPort: { id: '${gatewayId}/frontendPorts/tls' }
        protocol: 'Https'
        hostName: listenerHost
        sslCertificate: { id: '${gatewayId}/sslCertificates/listener' }
      }
    }]
    backendAddressPools: concat([{ name: 'app', properties: { backendAddresses: [{ fqdn: apps[0].properties.defaultHostName }] } }, { name: 'sink', properties: { backendAddresses: [] } }], expenseSqlAdmin != null ? [{name: 'expenses', properties: {backendAddresses: [{fqdn: expenses!.outputs.webHost}]}}] : [])
    probes: [{
      name: 'readiness'
      properties: {
        protocol: 'Https'
        pickHostNameFromBackendHttpSettings: true
        path: '/health'
        interval: 30
        timeout: 10
        unhealthyThreshold: 3
        match: { statusCodes: ['200'] }
      }
    }]
    backendHttpSettingsCollection: [{
      name: 'app'
      properties: {
        cookieBasedAffinity: 'Disabled'
        port: 443
        protocol: 'Https'
        pickHostNameFromBackendAddress: true
        probe: { id: '${gatewayId}/probes/readiness' }
        requestTimeout: 30
      }
    }]
    urlPathMaps: [{
      name: 'public-paths'
      properties: {
        defaultBackendAddressPool: { id: '${gatewayId}/backendAddressPools/sink' }
        defaultBackendHttpSettings: { id: '${gatewayId}/backendHttpSettingsCollection/app' }
        pathRules: concat([{
          name: 'external-only'
          properties: {
            paths: ['/catalog']
            backendAddressPool: { id: '${gatewayId}/backendAddressPools/app' }
            backendHttpSettings: { id: '${gatewayId}/backendHttpSettingsCollection/app' }
          }
        }], expenseSqlAdmin != null ? [{
          name: 'expenses'
          properties: {
            paths: ['/expenses', '/expenses/*']
            backendAddressPool: {id: '${gatewayId}/backendAddressPools/expenses'}
            backendHttpSettings: {id: '${gatewayId}/backendHttpSettingsCollection/app'}
          }
        }] : [])
      }
    }]
    requestRoutingRules: [{
      name: 'public'
      properties: {
        ruleType: 'PathBasedRouting'
        priority: 100
        httpListener: { id: '${gatewayId}/httpListeners/https' }
        urlPathMap: { id: '${gatewayId}/urlPathMaps/public-paths' }
      }
    }]
  }
  dependsOn: [aseRecords, aseLink]
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${name}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
var logging = { workspaceId: workspace.id, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
resource gatewayLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: gw
  name: 'workload-logs'
  properties: logging
}
resource aseLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: ase
  name: 'workload-logs'
  properties: logging
}
resource firewallLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: firewall
  name: 'workload-logs'
  properties: logging
}
resource dataLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: cosmos
  name: 'workload-logs'
  properties: logging
}
resource cache 'Microsoft.Cache/redisEnterprise@2025-07-01' = if (highAvailability) {
  name: 'cache-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Balanced_B3' }
  properties: { highAvailability: 'Enabled', publicNetworkAccess: 'Disabled', minimumTlsVersion: '1.2' }
}
resource cacheDb 'Microsoft.Cache/redisEnterprise/databases@2025-07-01' = if (highAvailability) {
  parent: cache
  name: 'default'
  properties: { clientProtocol: 'Encrypted', clusteringPolicy: 'EnterpriseCluster', evictionPolicy: 'VolatileLRU', accessKeysAuthentication: 'Disabled', port: 10000 }
}
resource cacheUser 'Microsoft.Cache/redisEnterprise/databases/accessPolicyAssignments@2025-07-01' = if (highAvailability) {
  parent: cacheDb
  name: 'web'
  properties: { accessPolicyName: 'default', user: { objectId: identities[0].properties.principalId } }
}
resource cacheZone 'Microsoft.Network/privateDnsZones@2024-06-01' = if (highAvailability) {
  name: 'privatelink.redis.azure.net'
  location: 'global'
  tags: resourceTags
}
resource cacheLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = if (highAvailability) {
  name: 'workload'
  parent: cacheZone
  location: 'global'
  tags: resourceTags
  properties: { registrationEnabled: false, virtualNetwork: { id: vnet.id } }
}
resource cachePe 'Microsoft.Network/privateEndpoints@2024-05-01' = if (highAvailability) {
  name: 'pe-cache-${name}'
  location: location
  tags: resourceTags
  properties: {
    subnet: { id: network[2].id }
    privateLinkServiceConnections: [{ name: 'cache', properties: { privateLinkServiceId: cache!.id, groupIds: ['redisEnterprise'] } }]
  }
}
resource cacheRegistration 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = if (highAvailability) {
  name: 'private'
  parent: cachePe
  properties: { privateDnsZoneConfigs: [{ name: 'cache', properties: { privateDnsZoneId: cacheZone!.id } }] }
}
resource cacheMetrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (highAvailability) {
  name: 'cache-metrics'
  scope: cache
  properties: { workspaceId: workspace.id, metrics: [{ category: 'AllMetrics', enabled: true }] }
}
output publicIp string = publicIps[0].properties.ipAddress
output dataEndpoint string = cosmos.properties.documentEndpoint
output expensePrincipals object = expenseSqlAdmin != null ? expenses!.outputs.principals : {}
