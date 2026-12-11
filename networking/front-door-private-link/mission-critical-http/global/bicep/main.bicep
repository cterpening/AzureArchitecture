@minLength(3)
@maxLength(15)
param nameSuffix string
param listenerHost string
param certificateIdentityId string
@description('ARM ID of the backing Key Vault secret, ending in /vaults/<vault>/secrets/<certificate>.')
param certificateResourceId string
type stamp = {
  region: string
  site_id: string
  hostname: string
  gateway_public_ip_id: string
}
param stampInputs { primary: stamp, secondary: stamp }
@allowed(['edge', 'canary', 'gateways'])
param trafficMode string = 'edge'
param tags object = {}
var prefix = 'mch-${nameSuffix}'
var p = stampInputs.primary
var s2 = stampInputs.secondary
var valid = toLower(p.region) != toLower(s2.region) && toLower(p.site_id) != toLower(s2.site_id) && toLower(p.hostname) != toLower(s2.hostname) && toLower(p.gateway_public_ip_id) != toLower(s2.gateway_public_ip_id)
var stamps = valid ? [union(p, { role: 'primary' }), union(s2, { role: 'secondary' })] : fail('Supply two distinct regional site and public IP outputs.')
var resourceTags = union({
  Environment: 'dev'
  Workload: 'mission-critical-http'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)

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
    hostName: s.hostname
    originHostHeader: s.hostname
    httpPort: 80
    httpsPort: 443
    priority: i + 1
    weight: 1000
    enforceCertificateNameCheck: true
    sharedPrivateLinkResource: {
      groupId: 'sites'
      privateLink: { id: s.site_id }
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

resource waf 'Microsoft.Network/frontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: 'wafingress${nameSuffix}'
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
  location: stampInputs.primary.region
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


var monitor = {
  protocol: 'HTTPS'
  port: 443
  path: '/health'
  intervalInSeconds: 30
  timeoutInSeconds: 9
  toleratedNumberOfFailures: 3
  customHeaders: [{ name: 'Host', value: listenerHost }]
  expectedStatusCodeRanges: [{ min: 200, max: 200 }]
}
resource regional 'Microsoft.Network/trafficManagerProfiles@2022-04-01' = {
  name: '${prefix}-regional'
  location: 'global'
  tags: resourceTags
  properties: {
    trafficRoutingMethod: 'Performance'
    dnsConfig: { relativeName: '${prefix}-regional', ttl: 30 }
    monitorConfig: monitor
    endpoints: [for s in stamps: {
      name: s.role
      type: 'Microsoft.Network/trafficManagerProfiles/azureEndpoints'
      properties: { targetResourceId: s.gateway_public_ip_id, endpointStatus: 'Enabled' }
    }]
  }
}
resource global 'Microsoft.Network/trafficManagerProfiles@2022-04-01' = {
  name: '${prefix}-global'
  location: 'global'
  tags: resourceTags
  properties: {
    trafficRoutingMethod: 'Weighted'
    dnsConfig: { relativeName: '${prefix}-global', ttl: 30 }
    monitorConfig: monitor
    endpoints: [
      {
        name: 'front-door'
        type: 'Microsoft.Network/trafficManagerProfiles/externalEndpoints'
        properties: { target: endpoint.properties.hostName, alwaysServe: 'Enabled', weight: 99, endpointStatus: trafficMode == 'gateways' ? 'Disabled' : 'Enabled' }
      }
      {
        name: 'regional-gateways'
        type: 'Microsoft.Network/trafficManagerProfiles/nestedEndpoints'
        properties: { targetResourceId: regional.id, minChildEndpoints: 1, weight: 1, endpointStatus: trafficMode == 'edge' ? 'Disabled' : 'Enabled' }
      }
    ]
  }
}
resource globalHealth 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'traffic-health'
  scope: global
  properties: { workspaceId: workspace.id, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
}
resource regionalHealth 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'traffic-health'
  scope: regional
  properties: { workspaceId: workspace.id, logs: [{ categoryGroup: 'allLogs', enabled: true }] }
}
output clientCname string = global.properties.dnsConfig.fqdn
output edgeHostname string = endpoint.properties.hostName
output domainValidationToken string = domain.properties.validationProperties.validationToken
