param namePrefix string
param tags object
param location string
param appId string
param appHostname string
param profileName string
param endpointName string
param adminCidrs string[]
resource profile 'Microsoft.Cdn/profiles@2024-09-01' existing = { name: profileName }
resource endpoint 'Microsoft.Cdn/profiles/afdEndpoints@2024-09-01' existing = { parent: profile, name: endpointName }
resource group 'Microsoft.Cdn/profiles/originGroups@2024-09-01' = {
  name: 'wordpress'
  parent: profile
  properties: { loadBalancingSettings: { sampleSize: 4, successfulSamplesRequired: 3, additionalLatencyInMilliseconds: 50 } }
}
resource origin 'Microsoft.Cdn/profiles/originGroups/origins@2024-09-01' = {
  name: 'app'
  parent: group
  properties: {
    hostName: appHostname
    originHostHeader: appHostname
    enforceCertificateNameCheck: true
    enabledState: 'Enabled'
    httpPort: 80
    httpsPort: 443
    priority: 1
    weight: 1000
    sharedPrivateLinkResource: {
      groupId: 'sites'
      privateLink: { id: appId }
      privateLinkLocation: location
      requestMessage: 'WordPress Front Door origin'
    }
  }
}
var pathRule = { matchVariable: 'RequestUri', operator: 'Contains', matchValue: ['/wp-admin', '/wp-login.php'], transforms: ['UrlDecode', 'Lowercase'] }
resource waf 'Microsoft.Network/frontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: 'waf${namePrefix}'
  location: 'global'
  tags: tags
  sku: { name: 'Premium_AzureFrontDoor' }
  properties: {
    policySettings: { enabledState: 'Enabled', mode: 'Prevention' }
    managedRules: { managedRuleSets: [{ ruleSetType: 'Microsoft_DefaultRuleSet', ruleSetVersion: '2.1', ruleSetAction: 'Block' }] }
    customRules: {
      rules: [{
        name: 'RestrictWordPressAdmin'
        ruleType: 'MatchRule'
        priority: 10
        enabledState: 'Enabled'
        action: 'Block'
        matchConditions: concat([pathRule], empty(adminCidrs) ? [] : [{
          matchVariable: 'SocketAddr'
          operator: 'IPMatch'
          negateCondition: true
          matchValue: adminCidrs
        }])
      }]
    }
  }
}
resource security 'Microsoft.Cdn/profiles/securityPolicies@2024-09-01' = {
  name: 'wordpress-waf'
  parent: profile
  properties: {
    parameters: {
      type: 'WebApplicationFirewall'
      wafPolicy: { id: waf.id }
      associations: [{ domains: [{ id: endpoint.id }], patternsToMatch: ['/*'] }]
    }
  }
}
resource route 'Microsoft.Cdn/profiles/afdEndpoints/routes@2024-09-01' = {
  name: 'wordpress'
  parent: endpoint
  properties: {
    originGroup: { id: group.id }
    enabledState: 'Enabled'
    supportedProtocols: ['Http', 'Https']
    httpsRedirect: 'Enabled'
    forwardingProtocol: 'HttpsOnly'
    linkToDefaultDomain: 'Enabled'
    patternsToMatch: ['/*']
  }
  dependsOn: [origin, security]
}
