@minLength(3)
@maxLength(15)
param nameSuffix string
param listenerHost string
param certificateIdentityId string
@description('ARM ID of the backing Key Vault secret, ending in /vaults/<vault>/secrets/<certificate>.')
param certificateResourceId string
param privateLinkRegion string
param privateLinkServiceId string
param originHostname string
param tags object = {}
var prefix = 'aks-${nameSuffix}'
var parts = split(toLower(privateLinkServiceId), '/')
var validOrigin = length(parts) == 9 && parts[?1] == 'subscriptions' && parts[?3] == 'resourcegroups' && parts[?5] == 'providers' && parts[?6] == 'microsoft.network' && parts[?7] == 'privatelinkservices' && !empty(parts[?8]) && toLower(originHostname) != toLower(listenerHost)
var resourceTags = union({
  Environment: 'dev'
  Workload: 'aks-front-door'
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

resource origin 'Microsoft.Cdn/profiles/originGroups/origins@2024-09-01' = {
  parent: group
  name: validOrigin ? 'aks' : fail('Supply an AKS Private Link Service resource ID and a distinct origin TLS hostname.')
  properties: {
    enabledState: 'Enabled'
    hostName: originHostname
    originHostHeader: originHostname
    httpPort: 80
    httpsPort: 443
    priority: 1
    weight: 1000
    enforceCertificateNameCheck: true
    sharedPrivateLinkResource: {
      privateLink: { id: privateLinkServiceId }
      privateLinkLocation: privateLinkRegion
      requestMessage: 'Private Front Door ${prefix} AKS origin'
    }
  }
}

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
    linkToDefaultDomain: 'Disabled'
    customDomains: [{ id: domain.id }]
  }
  dependsOn: [origin]
}

resource waf 'Microsoft.Network/frontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: 'wafaks${nameSuffix}'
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
  location: privateLinkRegion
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



output edgeEndpoint string = endpoint.properties.hostName
output frontDoorId string = profile.properties.frontDoorId
output domainValidationToken string = domain.properties.validationProperties.validationToken
