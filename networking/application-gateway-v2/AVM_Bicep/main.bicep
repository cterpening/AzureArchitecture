@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'network-team@example.com'
@description('Cost center')
param costCenter string = 'CC-NET-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

@description('An RSA SSH public key enables the Azure Firewall path and its private HTTP backend VM.')
param inspectedBackendSshPublicKey string = ''

var inspectedBackend = !empty(inspectedBackendSshPublicKey)
var backendIp = '10.0.3.4'

var tags = {
  Environment: environment
  Workload: 'appgw'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module network '../bicep/gateway-network.bicep' = {
  name: 'gateway-network-${environment}'
  params: {
    environment: environment
    location: location
    tags: tags
    sshPublicKey: inspectedBackendSshPublicKey
  }
}

resource pip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-appgw-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// The current AVM manages a dedicated WAF policy. The gateway retains its existing routing and capacity, with OWASP 3.2 in Prevention mode. Review existing WAF configuration with the Azure migration workflow before adopting a policy.
module wafPolicyAvm 'br/public:avm/res/network/application-gateway-web-application-firewall-policy:0.3.0' = {
  name: 'avm-${uniqueString(deployment().name, 'appgw-${environment}-waf', 'wafPolicy')}'
  params: {
    name: 'appgw-${environment}-waf'
    location: location
    tags: tags
    policySettings: {
      state: 'Enabled'
      mode: 'Prevention'
      requestBodyCheck: true
      maxRequestBodySizeInKb: 128
      fileUploadLimitInMb: 100
    }
    customRules: inspectedBackend ? [
        {
          name: 'BlockTestPath'
          priority: 10
          ruleType: 'MatchRule'
          action: 'Block'
          matchConditions: [
            {
              matchVariables: [{ variableName: 'RequestUri' }]
              operator: 'BeginsWith'
              matchValues: ['/blocked']
            }
          ]
        }
      ] : null
    managedRules: {
      managedRuleSets: [
        {
          ruleSetType: 'OWASP'
          ruleSetVersion: '3.2'
        }
      ]
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource wafPolicy 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2024-05-01' existing = {
  name: 'appgw-${environment}-waf'
}

resource appGateway 'Microsoft.Network/applicationGateways@2023-04-01' = {
  name: 'appgw-${environment}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'WAF_v2'
      tier: 'WAF_v2'
      capacity: 2
    }
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: network.outputs.gatewaySubnetId
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'frontend-public'
        properties: {
          publicIPAddress: {
            id: pip.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'port-80'
        properties: {
          port: 80
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'backend-pool'
        ...(inspectedBackend ? { properties: { backendAddresses: [{ ipAddress: backendIp }] } } : {})
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'http-settings'
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Disabled'
          requestTimeout: 30
        }
      }
    ]
    httpListeners: [
      {
        name: 'http-listener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendIPConfigurations',
              'appgw-${environment}',
              'frontend-public'
            )
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', 'appgw-${environment}', 'port-80')
          }
          protocol: 'Http'
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'routing-rule'
        properties: {
          ruleType: 'Basic'
          priority: 100
          httpListener: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/httpListeners',
              'appgw-${environment}',
              'http-listener'
            )
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendAddressPools',
              'appgw-${environment}',
              'backend-pool'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              'appgw-${environment}',
              'http-settings'
            )
          }
        }
      }
    ]
    firewallPolicy: { id: wafPolicy.id }
  }
  dependsOn: [
    wafPolicyAvm
  ]
}

output appGatewayId string = appGateway.id
output gatewayPublicIp string = pip.properties.ipAddress
