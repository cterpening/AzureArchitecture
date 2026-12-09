@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('CIDR block for the Virtual Network')
param vnetCidr string = '10.0.0.0/16'

@description('CIDR block for the Application Gateway dedicated subnet')
param agwSubnetCidr string = '10.0.1.0/24'

@description('Instance count capacity for Application Gateway WAF_v2')
@minValue(1)
@maxValue(125)
param capacity int = 2

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Additional custom tags')
param tags object = {}

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Internal'
  },
  tags
)

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var userAssignedIdentityName = 'id-agw-${projectName}-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${resourceSuffix}'
var publicIpName = 'pip-agw-${projectName}-${resourceSuffix}'
var appGatewayName = 'agw-${projectName}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource managedIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: userAssignedIdentityName
  location: location
  tags: commonTags
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetCidr
      ]
    }
    subnets: [
      {
        name: 'snet-agw'
        properties: {
          addressPrefix: agwSubnetCidr
        }
      }
    ]
  }
}

resource publicIp 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: publicIpName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// The current AVM manages a dedicated WAF policy. The gateway retains its existing routing and capacity, with OWASP 3.2 in Prevention mode. Review existing WAF configuration with the Azure migration workflow before adopting a policy.
module wafPolicyAvm 'br/public:avm/res/network/application-gateway-web-application-firewall-policy:0.3.0' = {
  name: 'avm-${uniqueString(deployment().name, '${appGatewayName}-waf', 'wafPolicy')}'
  params: {
    name: '${appGatewayName}-waf'
    location: location
    tags: commonTags
    policySettings: {
      state: 'Enabled'
      mode: 'Prevention'
      requestBodyCheck: true
      maxRequestBodySizeInKb: 128
      fileUploadLimitInMb: 100
    }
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
  name: '${appGatewayName}-waf'
}

resource appGateway 'Microsoft.Network/applicationGateways@2023-05-01' = {
  name: appGatewayName
  location: location
  tags: commonTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${managedIdentity.id}': {}
    }
  }
  properties: {
    sku: {
      name: 'WAF_v2'
      tier: 'WAF_v2'
      capacity: capacity
    }
    gatewayIPConfigurations: [
      {
        name: 'gw-ip-config'
        properties: {
          subnet: {
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-agw')
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'fe-ip-config'
        properties: {
          publicIPAddress: {
            id: publicIp.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'fe-port-80'
        properties: {
          port: 80
        }
      }
      {
        name: 'fe-port-443'
        properties: {
          port: 443
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'default-backend'
        properties: {}
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'default-http-settings'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          requestTimeout: 60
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
              appGatewayName,
              'fe-ip-config'
            )
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', appGatewayName, 'fe-port-80')
          }
          protocol: 'Http'
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'http-routing-rule'
        properties: {
          ruleType: 'Basic'
          priority: 100
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', appGatewayName, 'http-listener')
          }
          backendAddressPool: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendAddressPools',
              appGatewayName,
              'default-backend'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              appGatewayName,
              'default-http-settings'
            )
          }
        }
      }
    ]
    firewallPolicy: { id: wafPolicy.id }
  }
  dependsOn: [vnet, wafPolicyAvm]
}

resource appGatewayDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-agw-${resourceSuffix}'
  scope: appGateway
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ApplicationGatewayAccessLog'
        enabled: true
      }
      {
        category: 'ApplicationGatewayFirewallLog'
        enabled: true
      }
      {
        category: 'ApplicationGatewayPerformanceLog'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output resourceGroupName string = resourceGroup().name
output appGatewayId string = appGateway.id
output appGatewayPublicIp string = publicIp.properties.ipAddress
output logAnalyticsWorkspaceId string = logAnalytics.id
