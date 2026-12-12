import { edgeConfig } from './types.bicep'
param edge edgeConfig
@minLength(101)
param backendCaDerBase64 string
param tags object = {}

var secret = split(edge.secret_resource_id,'/')
var policy = split(edge.firewall_policy_id,'/')
var certUri = 'https://${toLower(secret[8])}.vault.azure.net/secrets/${toLower(secret[10])}'
var valid = length(union(edge.dispatcher_ips, edge.dispatcher_ips)) >= 2 && edge.router_ip != edge.connector_ip && !contains(map(edge.btp_hosts, host => contains(host, '*') || !contains(host, '.') || contains(host, '/')),true) && !contains(map(edge.vendor_networks, prefix => int(split(prefix,'/')[1]) == 0),true) && (toLower(edge.secret_uri) == certUri || toLower(edge.secret_uri) == '${certUri}/') && toLower(resourceGroup().name) == toLower(edge.hub_resource_group)
var commonTags = union({
  Environment: 'prod'
  Workload: 'SAPInternet'
  ManagedBy: 'Bicep'
  Owner: 'SAP Basis'
  CostCenter: 'EnterpriseApps'
  DataClassification: 'Confidential'
}, tags)
resource hub 'Microsoft.Network/virtualNetworks@2024-05-01' existing = { name: edge.hub_vnet_name }
resource link 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-05-01' = {
  parent: hub
  name: valid ? 'to-${edge.name}-perimeter' : fail('Supply explicit SAP hosts, support prefixes, matching TLS secret and hub scope.')
  properties: {
    remoteVirtualNetwork: { id: edge.perimeter_vnet_id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}
resource ip 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: '${edge.name}-waf'
  location: edge.region
  tags: commonTags
  sku: { name: 'Standard' }
  zones: ['1','2','3']
  properties: { publicIPAllocationMethod: 'Static' }
}
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${edge.name}-gateway'
  location: edge.region
  tags: commonTags
}
module access 'secret-access.bicep' = {
  scope: resourceGroup(secret[2],secret[4])
  name: '${edge.name}-cert-access'
  params: { vault: secret[8], secret: secret[10], principalId: identity.properties.principalId }
}
module rules 'firewall.bicep' = {
  scope: resourceGroup(policy[2], policy[4])
  name: '${edge.name}-firewall'
  params: { edge: edge }
}
resource waf 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' = {
  name: '${edge.name}-fiori'
  location: edge.region
  tags: commonTags
  properties: {
    policySettings: { state: 'Enabled', mode: 'Prevention', requestBodyCheck: true }
    customRules: [{
      name: 'RestrictDispatcherAdministration'
      priority: 10
      ruleType: 'MatchRule'
      action: 'Block'
      matchConditions: [{
        matchVariables: [{ variableName: 'RequestUri' }]
        operator: 'BeginsWith'
        transforms: ['Lowercase']
        matchValues: ['/sap/wdisp/admin']
      }]
    }]
    managedRules: { managedRuleSets: [{ ruleSetType: 'OWASP', ruleSetVersion: '3.2' }] }
  }
}
var name = '${edge.name}-gateway'
var id = resourceId('Microsoft.Network/applicationGateways', name)
resource gateway 'Microsoft.Network/applicationGateways@2024-05-01' = {
  name: name
  dependsOn: [access]
  location: edge.region
  tags: commonTags
  zones: ['1','2','3']
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identity.id}': {} } }
  properties: {
    sku: { name: 'WAF_v2', tier: 'WAF_v2' }
    enableHttp2: true
    autoscaleConfiguration: { minCapacity: 2, maxCapacity: 8 }
    firewallPolicy: { id: waf.id }
    sslPolicy: { policyType: 'Predefined', policyName: 'AppGwSslPolicy20220101S' }
    sslCertificates: [{ name: 'sap-tls', properties: { keyVaultSecretId: edge.secret_uri } }]
    trustedRootCertificates: [{ name: 'sap-dispatcher-ca', properties: { data: backendCaDerBase64 } }]
    gatewayIPConfigurations: [{ name: 'hub', properties: { subnet: { id: '${hub.id}/subnets/${edge.waf_subnet}' } } }]
    frontendPorts: [{ name: 'https', properties: { port: 443 } }]
    frontendIPConfigurations: [{ name: 'public', properties: { publicIPAddress: { id: ip.id } } }]
    backendAddressPools: [{ name: 'dispatchers', properties: { backendAddresses: map(edge.dispatcher_ips, addr => { ipAddress: addr }) } }]
    probes: [{
      name: 'sap-ping'
      properties: {
        protocol: 'Https'
        host: edge.hostname
        path: '/sap/public/ping'
        interval: 30
        timeout: 15
        unhealthyThreshold: 3
        match: { statusCodes: ['200-299'] }
      }
    }]
    backendHttpSettingsCollection: [{
      name: 'reencrypt'
      properties: {
        protocol: 'Https'
        port: 443
        cookieBasedAffinity: 'Disabled'
        hostName: edge.hostname
        probe: { id: '${id}/probes/sap-ping' }
        trustedRootCertificates: [{ id: '${id}/trustedRootCertificates/sap-dispatcher-ca' }]
        requestTimeout: 60
      }
    }]
    httpListeners: [{
      name: 'fiori'
      properties: {
        frontendIPConfiguration: { id: '${id}/frontendIPConfigurations/public' }
        frontendPort: { id: '${id}/frontendPorts/https' }
        protocol: 'Https'
        sslCertificate: { id: '${id}/sslCertificates/sap-tls' }
        hostName: edge.hostname
        requireServerNameIndication: true
      }
    }]
    requestRoutingRules: [{
      name: 'fiori'
      properties: {
        priority: 100
        ruleType: 'Basic'
        httpListener: { id: '${id}/httpListeners/fiori' }
        backendAddressPool: { id: '${id}/backendAddressPools/dispatchers' }
        backendHttpSettings: { id: '${id}/backendHttpSettingsCollection/reencrypt' }
      }
    }]
  }
}
resource diag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: gateway
  name: 'sap-gateway'
  properties: {
    workspaceId: edge.workspace_id
    logs: [{ categoryGroup: 'allLogs', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}
output gatewayIp string = ip.properties.ipAddress
