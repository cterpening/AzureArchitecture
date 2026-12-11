@minLength(4)
@maxLength(37)
param name string
param location string
param listenerHost string
param certificateIdentityId string
@description('Versionless Key Vault secret URI for an enabled exportable PFX, accessible by the gateway identity.')
param certificateSecretUri string
param tags object = {}

var resourceTags = union({
  Environment: 'dev'
  Workload: 'mission-critical-http'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var code = loadFileAsBase64('../../../../front-door-waf/regional-private-origins/origin.cjs')
var startup = 'printf \'%s\' \'${code}\' | base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs'
var gatewayName = 'gw-${name}'
var gatewayId = resourceId('Microsoft.Network/applicationGateways', gatewayName)
// This public Azure design uses the same vault hostname as the Terraform entry point.
#disable-next-line no-hardcoded-env-urls
var validSecret = startsWith(certificateSecretUri, 'https://') && endsWith(split(certificateSecretUri, '/')[?2] ?? '', '.vault.azure.net') && (split(certificateSecretUri, '/')[?3] ?? '') == 'secrets' && !empty(split(certificateSecretUri, '/')[?4] ?? '') && (length(split(certificateSecretUri, '/')) == 5 || (endsWith(certificateSecretUri, '/') && length(split(certificateSecretUri, '/')) == 6))

resource plan 'Microsoft.Web/serverfarms@2024-11-01' = {
  name: 'plan-${name}'
  location: location
  tags: resourceTags
  kind: 'linux'
  sku: { name: 'P1v3' }
  properties: { reserved: true }
}
resource site 'Microsoft.Web/sites@2024-11-01' = {
  name: 'app-${name}'
  location: location
  tags: resourceTags
  kind: 'app,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    clientAffinityEnabled: false
    publicNetworkAccess: 'Disabled'
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'NODE|24-lts'
      minTlsVersion: '1.2'
      appCommandLine: startup
      appSettings: [
        { name: 'ORIGIN_ROLE', value: name }
        { name: 'DEPLOYMENT_REGION', value: location }
        { name: 'ORIGIN_READY', value: 'true' }
      ]
    }
  }
}
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${name}'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: ['10.24.0.0/20'] }
    subnets: [
      { name: 'gateway', properties: { addressPrefix: '10.24.0.0/24' } }
      { name: 'origins', properties: { addressPrefix: '10.24.1.0/24' } }
    ]
  }
}
resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: 'privatelink.azurewebsites.net'
  location: 'global'
  tags: resourceTags
}
resource link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: zone
  name: 'link-${name}'
  location: 'global'
  tags: resourceTags
  properties: { registrationEnabled: false, virtualNetwork: { id: vnet.id } }
}
resource pe 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: 'pe-${name}'
  location: location
  tags: resourceTags
  properties: {
    subnet: { id: '${vnet.id}/subnets/origins' }
    privateLinkServiceConnections: [{
      name: 'site'
      properties: { privateLinkServiceId: site.id, groupIds: ['sites'] }
    }]
  }
}
resource group 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = {
  parent: pe
  name: 'sites'
  properties: {
    privateDnsZoneConfigs: [{ name: 'sites', properties: { privateDnsZoneId: zone.id } }]
  }
}
resource pip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static', dnsSettings: { domainNameLabel: name } }
}
resource waf 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' = {
  name: 'waf-${name}'
  location: location
  tags: resourceTags
  properties: {
    policySettings: { state: 'Enabled', mode: 'Prevention' }
    managedRules: { managedRuleSets: [{ ruleSetType: 'OWASP', ruleSetVersion: '3.2' }] }
    customRules: [{
      name: 'BlockAcceptancePath'
      priority: 100
      ruleType: 'MatchRule'
      action: 'Block'
      matchConditions: [{ matchVariables: [{ variableName: 'RequestUri' }], operator: 'EndsWith', matchValues: ['/waf-check'] }]
    }]
  }
}
resource gw 'Microsoft.Network/applicationGateways@2024-05-01' = {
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
    frontendIPConfigurations: [{ name: 'public', properties: { publicIPAddress: { id: pip.id } } }]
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
    backendAddressPools: [{ name: 'app', properties: { backendAddresses: [{ fqdn: site.properties.defaultHostName }] } }]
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
    requestRoutingRules: [{
      name: 'app'
      properties: {
        ruleType: 'Basic'
        priority: 100
        httpListener: { id: '${gatewayId}/httpListeners/https' }
        backendAddressPool: { id: '${gatewayId}/backendAddressPools/app' }
        backendHttpSettings: { id: '${gatewayId}/backendHttpSettingsCollection/app' }
      }
    }]
  }
  dependsOn: [link, group]
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${name}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'gateway'
  scope: gw
  properties: {
    workspaceId: workspace.id
    logs: [for category in ['ApplicationGatewayAccessLog', 'ApplicationGatewayFirewallLog']: { category: category, enabled: true }]
  }
}
output origin object = { region: location, site_id: site.id, hostname: site.properties.defaultHostName, gateway_public_ip_id: pip.id }
