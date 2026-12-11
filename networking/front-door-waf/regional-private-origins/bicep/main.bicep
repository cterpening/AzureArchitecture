@minLength(3)
@maxLength(15)
@description('Globally unique lowercase alphanumeric suffix for the App Service and Front Door DNS names.')
param nameSuffix string
@minLength(2)
@maxLength(2)
param regions string[] = ['eastus2', 'westus2']
param tags object = {}

var validSuffix = empty(filter(range(0, length(nameSuffix)), i => !contains('abcdefghijklmnopqrstuvwxyz0123456789', substring(nameSuffix, i, 1))))
var prefix = validSuffix && nameSuffix == toLower(nameSuffix) ? 'ingress-${nameSuffix}' : fail('Supply a lowercase alphanumeric suffix.')
var distinctRegions = length(union(regions, [])) == 2 && empty(filter(regions, r => empty(r) || r != toLower(r) || contains(r, ' ')))
var stamps = distinctRegions ? [{ role: 'primary', region: regions[0] }, { role: 'secondary', region: regions[1] }] : fail('Supply two distinct lowercase Azure region identifiers.')
var resourceTags = union({
  Environment: 'dev'
  Workload: 'regional-private-ingress'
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
    publicNetworkAccess: 'Disabled'
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'NODE|24-lts'
      minTlsVersion: '1.2'
      appCommandLine: startup
      appSettings: [
        { name: 'ORIGIN_ROLE', value: s.role }
        { name: 'DEPLOYMENT_REGION', value: s.region }
        { name: 'ORIGIN_READY', value: 'true' }
      ]
    }
  }
}]

resource profile 'Microsoft.Cdn/profiles@2024-09-01' = {
  name: 'afd-${prefix}'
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
      associations: [{ domains: [{ id: endpoint.id }], patternsToMatch: ['/*'] }]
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

output endpointHostname string = endpoint.properties.hostName
output webApps array = [for (s, i) in stamps: { role: s.role, name: sites[i].name }]
