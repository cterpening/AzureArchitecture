@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'

@description('Azure region (must support Dedicated HSM)')
param location string = resourceGroup().location

@description('Resource suffix')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('SWIFT VNet CIDR')
param swiftVnetCidr string = '10.20.0.0/16'

@description('Owner tag value')
param owner string = 'Treasury-Team'

@description('Cost center tag value')
param costCenter string = 'Finance'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var swiftVnetName = 'vnet-swift-${projectName}-${resourceSuffix}'
var nsgName = 'nsg-swift-${projectName}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var sbName = 'sb-${projectName}-${environment}-${resourceSuffix}'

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

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-04-01' = {
  name: nsgName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowSwiftGpi'
        properties: {
          priority: 100
          protocol: 'Tcp'
          access: 'Allow'
          direction: 'Inbound'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '443'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 4096
          protocol: '*'
          access: 'Deny'
          direction: 'Inbound'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

resource swiftVnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: swiftVnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [swiftVnetCidr]
    }
    subnets: [
      {
        name: 'snet-swift-messaging-${resourceSuffix}'
        properties: {
          addressPrefix: '10.20.1.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: 'snet-swift-hsm-${resourceSuffix}'
        properties: {
          addressPrefix: '10.20.2.0/28'
        }
      }
    ]
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: 'premium'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// The namespace module selects TLS 1.2 and requests zone redundancy in supported regions. An explicit access or zone setting in the starter takes precedence.
module serviceBusAvm 'br/public:avm/res/service-bus/namespace:0.17.2' = {
  name: 'avm-${uniqueString(deployment().name, sbName, 'serviceBus')}'
  params: {
    name: sbName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    skuObject: {
      name: 'Premium'
      tier: 'Premium'
      capacity: 1
    }
    disableLocalAuth: false
    authorizationRules: []
    requireInfrastructureEncryption: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource serviceBus 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' existing = {
  name: sbName
}

resource queueInbound 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  name: 'swift-inbound'
  parent: serviceBus
  properties: {
    requiresDuplicateDetection: true
    lockDuration: 'PT5M'
    maxDeliveryCount: 3
  }
  dependsOn: [
    serviceBusAvm
  ]
}

resource queueOutbound 'Microsoft.ServiceBus/namespaces/queues@2022-10-01-preview' = {
  name: 'swift-outbound'
  parent: serviceBus
  properties: {
    requiresDuplicateDetection: true
    lockDuration: 'PT5M'
    maxDeliveryCount: 3
  }
  dependsOn: [
    serviceBusAvm
  ]
}

resource sbDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-sb-${resourceSuffix}'
  scope: serviceBus
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'OperationalLogs'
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
    serviceBusAvm
  ]
}

output swiftVnetId string = swiftVnet.id
output serviceBusNamespaceName string = serviceBus.name
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
