@minLength(3)
@maxLength(15)
@description('Globally unique lowercase alphanumeric suffix for the App Service and Front Door DNS names.')
param nameSuffix string
@minLength(2)
@maxLength(2)
param regions string[] = ['eastus2', 'westus2']

param listenerHost string
param certificateIdentityId string
@description('ARM resource ID of the Key Vault secret backing the Front Door certificate.')
param certificateResourceId string
@allowed(['v1', 'v2'])
param release string = 'v1'
@description('CloudFront distribution hostname, populated after deploying the alternate CDN.')
param alternativeHost string = ''
@allowed(['edge', 'canary', 'cloudfront'])
param trafficMode string = 'edge'
param tags object = {}

var validSuffix = empty(filter(range(0, length(nameSuffix)), i => !contains('abcdefghijklmnopqrstuvwxyz0123456789', substring(nameSuffix, i, 1))))
var prefix = validSuffix && nameSuffix == toLower(nameSuffix) ? 'assets-${nameSuffix}' : fail('Supply a lowercase alphanumeric suffix.')
var distinctRegions = length(union(regions, [])) == 2 && empty(filter(regions, r => empty(r) || r != toLower(r) || contains(r, ' ')))
var stamps = distinctRegions ? [{ role: 'primary', region: regions[0] }, { role: 'secondary', region: regions[1] }] : fail('Supply two distinct lowercase Azure region identifiers.')
var resourceTags = union({
  Environment: 'dev'
  Workload: 'multi-cdn-content'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var encodedOrigin = loadFileAsBase64('../origin.cjs')
var startup = 'printf \'%s\' \'${encodedOrigin}\' | base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs'

resource plans 'Microsoft.Web/serverfarms@2024-11-01' = [for s in stamps: {
  name: 'asp-${prefix}-${s.role}'
  location: s.region
  kind: 'linux'
  tags: resourceTags
  sku: { name: 'P1v3' }
  properties: { reserved: true }
}]

resource sites 'Microsoft.Web/sites@2024-11-01' = [for (s, i) in stamps: {
  name: 'app-${prefix}-${s.role}'
  location: s.region
  kind: 'app,linux'
  tags: resourceTags
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plans[i].id
    httpsOnly: true
    publicNetworkAccess: 'Enabled'
    clientAffinityEnabled: false
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'NODE|24-lts'
      minTlsVersion: '1.2'
      appCommandLine: startup
      appSettings: [
        { name: 'RELEASE', value: release }
        { name: 'DEPLOYMENT_REGION', value: s.region }
        { name: 'ORIGIN_READY', value: 'true' }
      ]
    }
  }
}]

resource certificate 'Microsoft.Cdn/profiles/secrets@2024-09-01' = {
  parent: profile
  name: 'customer-tls'
  properties: { parameters: { type: 'CustomerCertificate', secretSource: { id: certificateResourceId }, useLatestVersion: true } }
}
resource domain 'Microsoft.Cdn/profiles/customDomains@2024-09-01' = {
  parent: profile
  name: 'app'
  properties: {
    hostName: listenerHost
    tlsSettings: { certificateType: 'CustomerCertificate', minimumTlsVersion: 'TLS12', secret: { id: certificate.id } }
  }
}

resource profile 'Microsoft.Cdn/profiles@2024-09-01' = {
  name: 'afd-${prefix}'
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${certificateIdentityId}': {} } }
  location: 'global'
  tags: resourceTags
  sku: { name: 'Premium_AzureFrontDoor' }
}

resource endpoint 'Microsoft.Cdn/profiles/afdEndpoints@2024-09-01' = {
  parent: profile
  name: 'edge-${prefix}'
  location: 'global'
  tags: resourceTags
  properties: { enabledState: 'Enabled' }
}

resource group 'Microsoft.Cdn/profiles/originGroups@2024-09-01' = {
  parent: profile
  name: 'regional'
  properties: {
    sessionAffinityState: 'Disabled'
    loadBalancingSettings: { sampleSize: 4, successfulSamplesRequired: 3 }
    healthProbeSettings: { probePath: '/health', probeProtocol: 'Https', probeRequestType: 'HEAD', probeIntervalInSeconds: 30 }
  }
}

resource origins 'Microsoft.Cdn/profiles/originGroups/origins@2024-09-01' = [for (s, i) in stamps: {
  parent: group
  name: s.role
  properties: {
    enabledState: 'Enabled'
    hostName: sites[i].properties.defaultHostName
    originHostHeader: sites[i].properties.defaultHostName
    httpPort: 80
    httpsPort: 443
    priority: i + 1
    weight: 1000
    enforceCertificateNameCheck: true
    sharedPrivateLinkResource: {
      groupId: 'sites'
      privateLink: { id: sites[i].id }
      privateLinkLocation: s.region
      requestMessage: 'Private Front Door ${prefix} ${s.role} origin'
    }
  }
}]

resource route 'Microsoft.Cdn/profiles/afdEndpoints/routes@2024-09-01' = {
  parent: endpoint
  name: 'all-paths'
  properties: {
    originGroup: { id: group.id }
    enabledState: 'Enabled'
    supportedProtocols: ['Http', 'Https']
    patternsToMatch: ['/*']
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
    customDomains: [{ id: domain.id }]
  }
  dependsOn: [origins]
}

resource assetRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2024-09-01' = {
  parent: endpoint
  name: 'assets'
  properties: {
    originGroup: { id: group.id }
    enabledState: 'Enabled'
    supportedProtocols: ['Http', 'Https']
    patternsToMatch: ['/assets/*']
    cacheConfiguration: { queryStringCachingBehavior: 'IgnoreQueryString' }
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    linkToDefaultDomain: 'Enabled'
    customDomains: [{ id: domain.id }]
  }
  dependsOn: [origins]
}

resource waf 'Microsoft.Network/frontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: 'wafassets${nameSuffix}'
  location: 'global'
  tags: resourceTags
  sku: { name: 'Premium_AzureFrontDoor' }
  properties: {
    policySettings: { enabledState: 'Enabled', mode: 'Prevention' }
    managedRules: { managedRuleSets: [{ ruleSetType: 'Microsoft_DefaultRuleSet', ruleSetVersion: '2.1', ruleSetAction: 'Block' }] }
    customRules: {
      rules: [{
        name: 'BlockAcceptancePath'
        priority: 100
        ruleType: 'MatchRule'
        action: 'Block'
        enabledState: 'Enabled'
        matchConditions: [{ matchVariable: 'RequestUri', operator: 'EndsWith', matchValue: ['/waf-check'] }]
      }]
    }
  }
}

resource security 'Microsoft.Cdn/profiles/securityPolicies@2024-09-01' = {
  parent: profile
  name: 'edge-waf'
  properties: {
    parameters: {
      type: 'WebApplicationFirewall'
      wafPolicy: { id: waf.id }
      associations: [{ domains: [{ id: endpoint.id }, { id: domain.id }], patternsToMatch: ['/*'] }]
    }
  }
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${prefix}'
  location: regions[0]
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: profile
  name: 'edge-decisions'
  properties: {
    workspaceId: workspace.id
    logs: [for category in ['FrontDoorAccessLog', 'FrontDoorHealthProbeLog', 'FrontDoorWebApplicationFirewallLog']: {
      category: category
      enabled: true
    }]
  }
}



var validAlternative = length(split(alternativeHost, '.')) == 3 && endsWith(alternativeHost, '.cloudfront.net') && !empty(first(split(alternativeHost, '.'))) && empty(filter(range(0, length(first(split(alternativeHost, '.')))), i => !contains('abcdefghijklmnopqrstuvwxyz0123456789', substring(alternativeHost, i, 1))))
var routing = (empty(alternativeHost) && trafficMode == 'edge') || validAlternative ? 'Weighted' : fail('Supply the CloudFront distribution hostname before enabling the alternative.')
resource traffic 'Microsoft.Network/trafficManagerProfiles@2022-04-01' = {
  name: 'cdn-${prefix}'
  location: 'global'
  tags: resourceTags
  properties: {
    trafficRoutingMethod: routing
    dnsConfig: { relativeName: 'cdn-${prefix}', ttl: 30 }
    monitorConfig: { protocol: 'HTTPS', port: 443, path: '/health' }
    endpoints: concat([
      {
        name: 'front-door'
        type: 'Microsoft.Network/trafficManagerProfiles/externalEndpoints'
        properties: { target: endpoint.properties.hostName, alwaysServe: 'Enabled', weight: 99, endpointStatus: trafficMode == 'cloudfront' ? 'Disabled' : 'Enabled' }
      }
    ], empty(alternativeHost) ? [] : [
      {
        name: 'cloudfront'
        type: 'Microsoft.Network/trafficManagerProfiles/externalEndpoints'
        properties: { target: alternativeHost, alwaysServe: 'Enabled', weight: 1, endpointStatus: trafficMode == 'edge' ? 'Disabled' : 'Enabled' }
      }
    ])
  }
}
resource health 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'traffic-health'
  scope: traffic
  properties: { workspaceId: workspace.id, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
}
output originsByRole object = { primary: sites[0].properties.defaultHostName, secondary: sites[1].properties.defaultHostName }
output edgeHostname string = endpoint.properties.hostName
output clientCname string = traffic.properties.dnsConfig.fqdn
output domainValidationToken string = domain.properties.validationProperties.validationToken
