@minLength(4)
@maxLength(37)
param name string
param location string
param listenerHost string
param certificateIdentityId string
@description('Versionless Key Vault secret URI for an enabled exportable PFX, accessible by the gateway identity.')
param certificateSecretUri string
param publisherEmail string
@description('Enable individually billed Azure DDoS IP Protection on the gateway public IP.')
param enableIpDdosProtection bool = false
param blockedCountries string[] = []
param tags object = {}
var boundaries = loadJsonContent('../boundaries.json')
var countryCodesValid = empty(filter(blockedCountries, c => length(c) != 2 || !empty(filter(range(0, length(c)), i => !contains('ABCDEFGHIJKLMNOPQRSTUVWXYZ', substring(c, i, 1))))))
var countryRules = countryCodesValid ? blockedCountries : fail('Supply uppercase two-letter country codes.')

var resourceTags = union({
  Environment: 'dev'
  Workload: 'protected-api'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var code = loadFileAsBase64('../backend.cjs')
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
  name: 'api-origin-${name}'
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
    }
  }
}

var nsgNames = map(items(boundaries.allowedFrom), x => x.key)
resource nsgs 'Microsoft.Network/networkSecurityGroups@2024-05-01' = [for n in items(boundaries.allowedFrom): {
  name: 'nsg-${n.key}'
  location: location
  tags: resourceTags
  properties: {
    securityRules: [for rule in items(n.value): {
      name: rule.key
      properties: {
        priority: rule.value.priority
        protocol: 'Tcp'
        direction: 'Inbound'
        access: rule.value.access
        sourceAddressPrefix: rule.value.source
        sourcePortRange: '*'
        destinationAddressPrefix: '*'
        destinationPortRange: first(rule.value.ports)
      }
    }]
  }
}]
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${name}'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: ['10.40.0.0/16'] }
    subnets: [for s in items(boundaries.subnets): {
      name: s.key
      properties: union({
        addressPrefix: s.value
        privateEndpointNetworkPolicies: s.key == 'privateEndpoints' ? 'NetworkSecurityGroupEnabled' : 'Disabled'
      }, contains(nsgNames, s.key) ? { networkSecurityGroup: { id: resourceId('Microsoft.Network/networkSecurityGroups', 'nsg-${s.key}') } } : {})
    }]
  }
  dependsOn: [nsgs]
}
resource apim 'Microsoft.ApiManagement/service@2024-05-01' = {
  name: 'apim-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Developer', capacity: 1 }
  identity: { type: 'SystemAssigned' }
  properties: {
    publisherName: 'API Platform'
    publisherEmail: publisherEmail
    virtualNetworkType: 'Internal'
    virtualNetworkConfiguration: { subnetResourceId: '${vnet.id}/subnets/apim' }
  }
}
resource apis 'Microsoft.ApiManagement/service/apis@2024-05-01' = [for scope in boundaries.services: {
  parent: apim
  name: scope
  properties: {
    displayName: '${scope} status'
    apiRevision: '1'
    path: scope
    protocols: ['https']
    serviceUrl: 'https://${site.properties.defaultHostName}'
    subscriptionRequired: true
  }
}]
resource ops 'Microsoft.ApiManagement/service/apis/operations@2024-05-01' = [for (scope, i) in boundaries.services: {
  parent: apis[i]
  name: 'status'
  properties: { displayName: 'Read status', method: 'GET', urlTemplate: '/status' }
}]
var policy = loadTextContent('../api-policy.xml')
resource policies 'Microsoft.ApiManagement/service/apis/policies@2024-05-01' = [for (scope, i) in boundaries.services: {
  parent: apis[i]
  name: 'policy'
  properties: { format: 'rawxml', value: replace(policy, 'SCOPE', scope) }
}]
resource subscriptions 'Microsoft.ApiManagement/service/subscriptions@2024-05-01' = [for (scope, i) in boundaries.services: {
  parent: apim
  name: '${scope}-client'
  properties: { displayName: '${scope} client', scope: apis[i].id, allowTracing: false, state: 'active' }
}]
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
    subnet: { id: '${vnet.id}/subnets/privateEndpoints' }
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

resource apimDns 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: '${apim.name}.azure-api.net'
  location: 'global'
  tags: resourceTags
}
resource apimLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: apimDns
  name: 'link-${name}'
  location: 'global'
  tags: resourceTags
  properties: { registrationEnabled: false, virtualNetwork: { id: vnet.id } }
}
resource apimRecord 'Microsoft.Network/privateDnsZones/A@2024-06-01' = {
  parent: apimDns
  name: '@'
  properties: { ttl: 30, aRecords: map(apim.properties.privateIPAddresses, ip => { ipv4Address: ip }) }
}
resource pip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'pip-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: {
    publicIPAllocationMethod: 'Static'
    dnsSettings: { domainNameLabel: name }
    ddosSettings: { protectionMode: enableIpDdosProtection ? 'Enabled' : 'VirtualNetworkInherited' }
  }
}
resource waf 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' = {
  name: 'waf-${name}'
  location: location
  tags: resourceTags
  properties: {
    policySettings: { state: 'Enabled', mode: 'Prevention' }
    managedRules: { managedRuleSets: [{ ruleSetType: 'OWASP', ruleSetVersion: '3.2' }, { ruleSetType: 'Microsoft_BotManagerRuleSet', ruleSetVersion: '1.1' }] }
    customRules: concat([{
      name: 'BlockAcceptancePath'
      priority: 100
      ruleType: 'MatchRule'
      action: 'Block'
      matchConditions: [{ matchVariables: [{ variableName: 'RequestUri' }], operator: 'EndsWith', matchValues: ['/waf-check'] }]
    }], empty(countryRules) ? [] : [{
      name: 'BlockedCountries'
      priority: 10
      ruleType: 'MatchRule'
      action: 'Block'
      matchConditions: [{ matchVariables: [{ variableName: 'RemoteAddr' }], operator: 'GeoMatch', matchValues: countryRules }]
    }])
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
    backendAddressPools: [{ name: 'app', properties: { backendAddresses: [{ fqdn: apimDns.name }] } }, { name: 'sink', properties: { backendAddresses: [] } }]
    probes: [{
      name: 'readiness'
      properties: {
        protocol: 'Https'
        pickHostNameFromBackendHttpSettings: true
        path: boundaries.probe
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
        pathRules: [{
          name: 'external-only'
          properties: {
            paths: [boundaries.edgePath]
            backendAddressPool: { id: '${gatewayId}/backendAddressPools/app' }
            backendHttpSettings: { id: '${gatewayId}/backendHttpSettingsCollection/app' }
          }
        }]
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
  dependsOn: [apimRecord, apimLink]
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

resource apimLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'gateway-decisions'
  scope: apim
  properties: { workspaceId: workspace.id, logs: [{ category: 'GatewayLogs', enabled: true }] }
}
output publicIp string = pip.properties.ipAddress
output internalHostname string = apimDns.name
output clientSubnetId string = '${vnet.id}/subnets/clients'
output subscriptionIds array = [for (scope, i) in boundaries.services: subscriptions[i].id]
