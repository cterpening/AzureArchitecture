@description('Resource group location')
param location string = resourceGroup().location

@description('Environment name (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Project name used in resource naming')
param projectName string = 'api-gateway'

@description('Application Gateway SKU name')
param appGatewaySku string = 'WAF_v2'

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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: 'Platform-Team'
  CostCenter: 'Engineering'
  DataClassification: 'Internal'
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
          ]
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

// Application Gateway (WAF v2, HTTP-only starter)
// For HTTPS: add a sslCertificates block referencing a PFX from Key Vault,
// then add an https-listener and a separate routing rule.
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
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, appGatewaySubnetName)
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
            id: resourceId(
              'Microsoft.Network/applicationGateways/frontendIPConfigurations',
              appGatewayName,
              'appgw-frontend-ip'
            )
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', appGatewayName, 'frontend-http-port')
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
              'apim-backend-pool'
            )
          }
          backendHttpSettings: {
            id: resourceId(
              'Microsoft.Network/applicationGateways/backendHttpSettingsCollection',
              appGatewayName,
              'apim-backend-settings'
            )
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
  dependsOn: [vnet]
  tags: commonTags
}

// API Management Managed Identity
resource apimIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: apimIdentityName
  location: location
  tags: commonTags
}

// API Management (Internal VNet mode)
// The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure's service-managed TLS cipher configuration.
module apimAvm 'br/public:avm/res/api-management/service:0.16.0' = {
  name: 'avm-${uniqueString(deployment().name, apimName, 'apim')}'
  params: {
    skuCapacity: 1
    enableDeveloperPortal: true
    customProperties: {}
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, apimSubnetName)
    name: apimName
    location: location
    tags: commonTags
    managedIdentities: {
      userAssignedResourceIds: [
        apimIdentity.id
      ]
    }
    sku: apimSku
    publisherName: apimPublisherName
    publisherEmail: apimPublisherEmail
    virtualNetworkType: 'Internal'
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    vnet
  ]
}

resource apim 'Microsoft.ApiManagement/service@2023-05-01-preview' existing = {
  name: apimName
}

// Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    accessPolicies: []
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    enabledForDeployment: true
    enabledForTemplateDeployment: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
  }
  tags: commonTags
}

// Diagnostic settings — Application Gateway
resource appGatewayDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${appGatewayName}-diag'
  scope: appGateway
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'ApplicationGatewayAccessLog'
        enabled: true
      }
      {
        category: 'ApplicationGatewayPerformanceLog'
        enabled: true
      }
      {
        category: 'ApplicationGatewayFirewallLog'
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

// Diagnostic settings — API Management
resource apimDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${apimName}-diag'
  scope: apim
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'GatewayLogs'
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
  dependsOn: [
    apimAvm
  ]
}

// Diagnostic settings — Key Vault
resource keyVaultDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${keyVaultName}-diag'
  scope: keyVault
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'AuditEvent'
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

@description('Resource group name')
output resourceGroupName string = resourceGroup().name

@description('Application Gateway ID')
output appGatewayId string = appGateway.id

@description('Application Gateway public IP')
output appGatewayPublicIp string = appGatewayPip.properties.ipAddress

@description('API Management ID')
output apimId string = apim.id

@description('API Management gateway URL')
output apimGatewayUrl string = apim.properties.gatewayUrl

@description('Virtual Network ID')
output vnetId string = vnet.id

@description('Key Vault ID')
output keyVaultId string = keyVault.id

@description('Key Vault URI')
output keyVaultUri string = keyVault.properties.vaultUri

@description('Log Analytics Workspace ID')
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id

@description('Application Insights ID')
output appInsightsId string = appInsights.id
