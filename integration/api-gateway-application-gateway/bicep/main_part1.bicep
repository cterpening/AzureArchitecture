@description('Resource group location')
param location string = resourceGroup().location

@description('Environment name (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Project name used in resource naming')
param projectName string = 'api-gateway'

@description('Application Gateway SKU name')
Param appGatewaySku string = 'WAF_v2'

@description('Application Gateway tier')
param appGatewayTier string = 'WAF_v2'

@description('Application Gateway capacity')
@minValue(1)
@maxValue(32)
param appGatewayCapacity int = 2

@description('API Management SKU')
@allowed(['Developer', 'Standard', 'Premium'])
param apimSku string = 'Developer'

@description('API Management publisher name')
param apimPublisherName string = 'API Publisher'

@description('API Management publisher email')
param apimPublisherEmail string = 'admin@contoso.com'

@description('Virtual network address space')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Application Gateway subnet CIDR')
param appGatewaySubnetCidr string = '10.0.1.0/24'

@description('API Management subnet CIDR')
param apimSubnetCidr string = '10.0.2.0/24'

@description('Backend subnet CIDR')
param backendSubnetCidr string = '10.0.3.0/24'

@description('WAF mode (Detection or Prevention)')
@allowed(['Detection', 'Prevention'])
param wafMode string = 'Prevention'

@description('Log retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Additional tags')
param tags object = {}

var resourcePrefix = '${projectName}-${environment}'
var keyVaultName = 'kv${projectName}${environment}${uniqueString(resourceGroup().id)}'
var appGatewayName = '${resourcePrefix}-appgw'
var apimName = '${resourcePrefix}-apim'
var logAnalyticsName = '${resourcePrefix}-law'
var appInsightsName = '${resourcePrefix}-ai'
var vnetName = '${resourcePrefix}-vnet'
var appGatewaySubnetName = '${resourcePrefix}-appgw-subnet'
var apimSubnetName = '${resourcePrefix}-apim-subnet'
var backendSubnetName = '${resourcePrefix}-backend-subnet'
var appGatewayNsgName = '${resourcePrefix}-appgw-nsg'
var apimNsgName = '${resourcePrefix}-apim-nsg'
var appGatewayPipName = '${resourcePrefix}-appgw-pip'
var apimIdentityName = '${resourcePrefix}-apim-identity'

var commonTags = union(tags, {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  Solution: 'api-gateway-application-gateway'
})

// Log Analytics Workspace
resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
  tags: commonTags
}

// Application Insights
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspace.id
  }
  tags: commonTags
}

// Virtual Network
resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressSpace
      ]
    }
    subnets: [
      {
        name: appGatewaySubnetName
        properties: {
          addressPrefix: appGatewaySubnetCidr
          networkSecurityGroup: {
            id: appGatewayNsg.id
          }
        }
      }
      {
        name: apimSubnetName
        properties: {
          addressPrefix: apimSubnetCidr
          networkSecurityGroup: {
            id: apimNsg.id
          }
          serviceEndpoints: [
            {
              service: 'Microsoft.ApiManagement'
            }
          }
          delegations: [
            {
              name: 'delegation'
              properties: {
                serviceName: 'Microsoft.ApiManagement/service'
              }
            }
          ]
        }
      }
      {
        name: backendSubnetName
        properties: {
          addressPrefix: backendSubnetCidr
        }
      }
    ]
  }
  tags: commonTags
}

// Application Gateway NSG
resource appGatewayNsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: appGatewayNsgName
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowHTTP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowHTTPS'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowGatewayManager'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '65200-65535'
          sourceAddressPrefix: 'GatewayManager'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 120
          direction: 'Inbound'
        }
      }
    ]
  }
  tags: commonTags
}

// APIM NSG
resource apimNsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: apimNsgName
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowAppGateway'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appGatewaySubnetCidr
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowBackend'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: backendSubnetCidr
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
    ]
  }
  tags: commonTags
}

// Public IP for Application Gateway
resource appGatewayPip 'Microsoft.Network/publicIPAddresses@2023-05-01' = {
  name: appGatewayPipName
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
  tags: commonTags
}

// Application Gateway
resource appGateway 'Microsoft.Network/applicationGateways@2023-05-01' = {
  name: appGatewayName
  location: location
  properties: {
    sku: {
      name: appGatewaySku
      tier: appGatewayTier
      capacity: appGatewayCapacity
    }
    gatewayIPConfigurations: [
      {
        name: 'appgw-ip-config'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/${appGatewaySubnetName}'
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'appgw-frontend-ip'
        properties: {
          publicIPAddress: {
            id: appGatewayPip.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'frontend-http-port'
        properties: {
          port: 80
        }
      }
      {
        name: 'frontend-https-port'
        properties: {
          port: 443
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'apim-backend-pool'
        properties: {
          backendAddresses: []
        }
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'apim-backend-settings'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          requestTimeout: 30
          pickHostNameFromBackendAddress: true
        }
      }
    ]
    httpListeners: [
      {
        name: 'http-listener'
        properties: {
          frontendIPConfiguration: {
            id: '${appGateway.id}/frontendIPConfigurations/appgw-frontend-ip'
          }
          frontendPort: {
            id: '${appGateway.id}/frontendPorts/frontend-http-port'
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
          httpListener: {
            id: '${appGateway.id}/httpListeners/http-listener'
          }
          backendAddressPool: {
            id: '${appGateway.id}/backendAddressPools/apim-backend-pool'
          }
          backendHttpSettings: {
            id: '${appGateway.id}/backendHttpSettingsCollection/apim-backend-settings'
          }
        }
      }
    ]
    webApplicationFirewallConfiguration: {
      enabled: true
      firewallMode: wafMode
      ruleSetType: 'OWASP'
      ruleSetVersion: '3.2'
      fileUploadLimitInMb: 100
      maxRequestBodySizeInKb: 128
    }
  }
  tags: commonTags
}

// API Management Managed Identity
resource apimIdentity 'Mic