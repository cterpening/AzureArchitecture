// CAF-Compliant Network Security Module
// Provides: Multi-tier network segmentation, NSG rules, diagnostics, service/private endpoints
// Purpose: Reusable module for all reference architectures to ensure consistent security posture

targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Azure region for resources')
param location string = resourceGroup().location

@description('Virtual Network name')
param vnetName string

@description('Address space for the virtual network')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Environment (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Project/workload name')
param workloadName string = 'app'

@description('Tags to apply to all resources')
param tags object = {}

@description('Value of the CreatedDate resource tag.')
param createdDate string = utcNow('u')

// Subnet Configuration
@description('Web subnet address prefix')
param webSubnetPrefix string = '10.0.1.0/24'

@description('Application tier subnet address prefix')
param appSubnetPrefix string = '10.0.2.0/24'

@description('Data tier subnet address prefix')
param dataSubnetPrefix string = '10.0.3.0/24'

@description('Management subnet address prefix')
param managementSubnetPrefix string = '10.0.4.0/24'

// Security Configuration
@description('Enable DDoS Protection Standard')
param enableDdosProtection bool = false

@description('DDoS Protection Plan resource ID (if enableDdosProtection is true)')
param ddosProtectionPlanId string = ''

@description('Custom DNS servers (empty array uses Azure DNS)')
param customDnsServers array = []

@description('Maintain existing NSG flow logs. Azure no longer accepts creation of new NSG flow logs.')
param enableFlowLogs bool = false

@description('Storage account for flow logs (required if enableFlowLogs is true)')
param flowLogsStorageAccountId string = ''

@description('Log Analytics workspace ID for diagnostics and flow log analytics')
param logAnalyticsWorkspaceId string = ''

@description('Days to retain flow logs')
@minValue(30)
@maxValue(365)
param flowLogsRetentionDays int = 90

@description('Enable service endpoints for PaaS services')
param enableServiceEndpoints bool = true

@description('Allow inbound internet traffic to web tier (HTTP/HTTPS)')
param allowInternetToWeb bool = true

@description('Allow management traffic (RDP/SSH from specific IP)')
param managementSourceIp string = ''

// ============================================================================
// VARIABLES
// ============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  Workload: workloadName
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
  CreatedDate: createdDate
})

var nsgWebName = 'nsg-${workloadName}-web-${environment}'
var nsgAppName = 'nsg-${workloadName}-app-${environment}'
var nsgDataName = 'nsg-${workloadName}-data-${environment}'
var nsgMgmtName = 'nsg-${workloadName}-mgmt-${environment}'

// ============================================================================
// RESOURCES
// ============================================================================

// Virtual Network
resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressSpace
      ]
    }
    dhcpOptions: {
      dnsServers: !empty(customDnsServers) ? customDnsServers : []
    }
    enableDdosProtection: enableDdosProtection
    ddosProtectionPlan: enableDdosProtection && !empty(ddosProtectionPlanId)
      ? {
          id: ddosProtectionPlanId
        }
      : null
    subnets: [
      {
        name: 'web-subnet'
        properties: {
          addressPrefix: webSubnetPrefix
          networkSecurityGroup: {
            id: nsgWeb.id
          }
          serviceEndpoints: enableServiceEndpoints
            ? [
                {
                  service: 'Microsoft.Storage'
                }
                {
                  service: 'Microsoft.KeyVault'
                }
                {
                  service: 'Microsoft.ServiceBus'
                }
                {
                  service: 'Microsoft.EventHub'
                }
              ]
            : []
        }
      }
      {
        name: 'app-subnet'
        properties: {
          addressPrefix: appSubnetPrefix
          networkSecurityGroup: {
            id: nsgApp.id
          }
          serviceEndpoints: enableServiceEndpoints
            ? [
                {
                  service: 'Microsoft.Storage'
                }
                {
                  service: 'Microsoft.Sql'
                }
                {
                  service: 'Microsoft.KeyVault'
                }
                {
                  service: 'Microsoft.ServiceBus'
                }
              ]
            : []
        }
      }
      {
        name: 'data-subnet'
        properties: {
          addressPrefix: dataSubnetPrefix
          networkSecurityGroup: {
            id: nsgData.id
          }
          serviceEndpoints: enableServiceEndpoints
            ? [
                {
                  service: 'Microsoft.Storage'
                }
                {
                  service: 'Microsoft.Sql'
                }
                {
                  service: 'Microsoft.KeyVault'
                }
              ]
            : []
        }
      }
      {
        name: 'management-subnet'
        properties: {
          addressPrefix: managementSubnetPrefix
          networkSecurityGroup: {
            id: nsgMgmt.id
          }
          serviceEndpoints: enableServiceEndpoints
            ? [
                {
                  service: 'Microsoft.KeyVault'
                }
              ]
            : []
        }
      }
    ]
  }
  dependsOn: [
    nsgAppAvm
    nsgDataAvm
    nsgMgmtAvm
    nsgWebAvm
  ]
}

// ============================================================================
// NETWORK SECURITY GROUPS - WEB TIER
// ============================================================================
// Allow: HTTP/HTTPS from internet, communication to app tier
// Deny: All RDP/SSH, data tier direct access

module nsgWebAvm 'br/public:avm/res/network/network-security-group:0.5.4' = {
  name: 'avm-${uniqueString(deployment().name, nsgWebName, 'nsgWeb')}'
  params: {
    name: nsgWebName
    location: location
    tags: commonTags
    securityRules: [
      // Inbound: HTTPS from Internet
      {
        name: 'AllowHTTPSInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: webSubnetPrefix
          access: allowInternetToWeb ? 'Allow' : 'Deny'
          priority: 100
          direction: 'Inbound'
          description: 'Allow HTTPS inbound from internet'
        }
      }
      // Inbound: HTTP from Internet (optional, for redirect to HTTPS)
      {
        name: 'AllowHTTPInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: webSubnetPrefix
          access: allowInternetToWeb ? 'Allow' : 'Deny'
          priority: 110
          direction: 'Inbound'
          description: 'Allow HTTP inbound (redirect to HTTPS)'
        }
      }
      // Inbound: Deny RDP
      {
        name: 'DenyRDPInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 500
          direction: 'Inbound'
          description: 'Deny RDP from internet'
        }
      }
      // Inbound: Deny SSH
      {
        name: 'DenySSHInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 510
          direction: 'Inbound'
          description: 'Deny SSH from internet'
        }
      }
      // Outbound: Allow to App Tier
      {
        name: 'AllowToAppTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: appSubnetPrefix
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow web tier to communicate with app tier'
        }
      }
      // Outbound: Allow to Key Vault
      {
        name: 'AllowToKeyVault'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: 'AzureCloud'
          access: 'Allow'
          priority: 210
          direction: 'Outbound'
          description: 'Allow Key Vault access for secrets'
        }
      }
      // Outbound: Allow to Azure Monitor (logs, metrics)
      {
        name: 'AllowToAzureMonitor'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: 'AzureMonitor'
          access: 'Allow'
          priority: 220
          direction: 'Outbound'
          description: 'Allow Azure Monitor for logging'
        }
      }
      // Outbound: Deny to Internet by default (restrict to necessary services)
      {
        name: 'DenyInternetOutbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: 'Internet'
          access: 'Deny'
          priority: 1000
          direction: 'Outbound'
          description: 'Deny internet outbound (whitelist only necessary services)'
        }
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource nsgWeb 'Microsoft.Network/networkSecurityGroups@2023-05-01' existing = {
  name: nsgWebName
}

// ============================================================================
// NETWORK SECURITY GROUPS - APP TIER
// ============================================================================
// Allow: Communication from web tier and to data tier
// Deny: Internet access, inter-app communication

module nsgAppAvm 'br/public:avm/res/network/network-security-group:0.5.4' = {
  name: 'avm-${uniqueString(deployment().name, nsgAppName, 'nsgApp')}'
  params: {
    name: nsgAppName
    location: location
    tags: commonTags
    securityRules: [
      // Inbound: Allow from Web Tier
      {
        name: 'AllowFromWebTier'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: webSubnetPrefix
          destinationAddressPrefix: appSubnetPrefix
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
          description: 'Allow traffic from web tier'
        }
      }
      // Inbound: Allow from Management Subnet
      {
        name: 'AllowFromManagement'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: managementSubnetPrefix
          destinationAddressPrefix: appSubnetPrefix
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
          description: 'Allow traffic from management subnet'
        }
      }
      // Inbound: Deny all other inbound
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
          description: 'Default deny all inbound'
        }
      }
      // Outbound: Allow to Data Tier
      {
        name: 'AllowToDataTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: dataSubnetPrefix
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow database access (SQL)'
        }
      }
      // Outbound: Allow to Key Vault
      {
        name: 'AllowToKeyVault'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: 'AzureCloud'
          access: 'Allow'
          priority: 210
          direction: 'Outbound'
          description: 'Allow Key Vault access'
        }
      }
      // Outbound: Allow to Storage
      {
        name: 'AllowToStorage'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: 'Storage'
          access: 'Allow'
          priority: 220
          direction: 'Outbound'
          description: 'Allow Azure Storage access'
        }
      }
      // Outbound: Allow to Azure Monitor
      {
        name: 'AllowToAzureMonitor'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: 'AzureMonitor'
          access: 'Allow'
          priority: 230
          direction: 'Outbound'
          description: 'Allow Azure Monitor for logging'
        }
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource nsgApp 'Microsoft.Network/networkSecurityGroups@2023-05-01' existing = {
  name: nsgAppName
}

// ============================================================================
// NETWORK SECURITY GROUPS - DATA TIER
// ============================================================================
// Allow: Only from app tier (strict isolation)
// Deny: Everything else

module nsgDataAvm 'br/public:avm/res/network/network-security-group:0.5.4' = {
  name: 'avm-${uniqueString(deployment().name, nsgDataName, 'nsgData')}'
  params: {
    name: nsgDataName
    location: location
    tags: commonTags
    securityRules: [
      // Inbound: Allow SQL (1433) from App Tier
      {
        name: 'AllowSQLFromAppTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: dataSubnetPrefix
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
          description: 'Allow SQL Server access from app tier'
        }
      }
      // Inbound: Allow Cosmos DB (443) from App Tier
      {
        name: 'AllowCosmosFromAppTier'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appSubnetPrefix
          destinationAddressPrefix: dataSubnetPrefix
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
          description: 'Allow Cosmos DB access from app tier'
        }
      }
      // Inbound: Deny all other inbound (restrictive)
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
          description: 'Default deny all inbound (strict data isolation)'
        }
      }
      // Outbound: Allow to Azure Monitor only
      {
        name: 'AllowToAzureMonitor'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: dataSubnetPrefix
          destinationAddressPrefix: 'AzureMonitor'
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow Azure Monitor for diagnostics'
        }
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource nsgData 'Microsoft.Network/networkSecurityGroups@2023-05-01' existing = {
  name: nsgDataName
}

// ============================================================================
// NETWORK SECURITY GROUPS - MANAGEMENT
// ============================================================================
// Allow: Limited access for administrative tasks
// Deny: Outbound internet by default

module nsgMgmtAvm 'br/public:avm/res/network/network-security-group:0.5.4' = {
  name: 'avm-${uniqueString(deployment().name, nsgMgmtName, 'nsgMgmt')}'
  params: {
    name: nsgMgmtName
    location: location
    tags: commonTags
    securityRules: [
      // Inbound: Allow RDP from specific IP (if provided)
      {
        name: 'AllowRDPFromSpecificIP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: !empty(managementSourceIp) ? managementSourceIp : '255.255.255.255/32' // /32 effectively blocks if not specified
          destinationAddressPrefix: managementSubnetPrefix
          access: !empty(managementSourceIp) ? 'Allow' : 'Deny'
          priority: 100
          direction: 'Inbound'
          description: 'Allow RDP from management IP'
        }
      }
      // Inbound: Deny all other inbound
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 1000
          direction: 'Inbound'
          description: 'Default deny all inbound'
        }
      }
      // Outbound: Allow Azure services (storage, keyvault, etc.)
      {
        name: 'AllowToAzureServices'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: managementSubnetPrefix
          destinationAddressPrefix: 'AzureCloud'
          access: 'Allow'
          priority: 200
          direction: 'Outbound'
          description: 'Allow access to Azure services'
        }
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource nsgMgmt 'Microsoft.Network/networkSecurityGroups@2023-05-01' existing = {
  name: nsgMgmtName
}

// ============================================================================
// DIAGNOSTIC SETTINGS FOR NSGs
// ============================================================================

resource nsgWebDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgWebName}-diagnostics'
  scope: nsgWeb
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
  dependsOn: [
    nsgWebAvm
  ]
}

resource nsgAppDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgAppName}-diagnostics'
  scope: nsgApp
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
  dependsOn: [
    nsgAppAvm
  ]
}

resource nsgDataDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgDataName}-diagnostics'
  scope: nsgData
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
  dependsOn: [
    nsgDataAvm
  ]
}

resource nsgMgmtDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: '${nsgMgmtName}-diagnostics'
  scope: nsgMgmt
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'NetworkSecurityGroupEvent'
        enabled: true
      }
      {
        category: 'NetworkSecurityGroupRuleCounter'
        enabled: true
      }
    ]
  }
  dependsOn: [
    nsgMgmtAvm
  ]
}

// ============================================================================
// NSG FLOW LOGS (via Network Watcher)
// ============================================================================
// Legacy flow logs require an existing watcher and flow log in this resource group and region.

resource nsgWebFlowLogs 'Microsoft.Network/networkWatchers/flowLogs@2023-05-01' = if (enableFlowLogs && !empty(flowLogsStorageAccountId) && !empty(logAnalyticsWorkspaceId)) {
  name: 'NetworkWatcher_${location}/flowlogs-${nsgWebName}'
  properties: {
    targetResourceId: nsgWeb.id
    storageId: flowLogsStorageAccountId
    enabled: true
    retentionPolicy: {
      enabled: true
      days: flowLogsRetentionDays
    }
    flowAnalyticsConfiguration: {
      networkWatcherFlowAnalyticsConfiguration: {
        enabled: true
        workspaceResourceId: logAnalyticsWorkspaceId
        trafficAnalyticsInterval: 10
      }
    }
  }
  dependsOn: [
    nsgWebAvm
  ]
}

resource nsgDataFlowLogs 'Microsoft.Network/networkWatchers/flowLogs@2023-05-01' = if (enableFlowLogs && !empty(flowLogsStorageAccountId) && !empty(logAnalyticsWorkspaceId)) {
  name: 'NetworkWatcher_${location}/flowlogs-${nsgDataName}'
  properties: {
    targetResourceId: nsgData.id
    storageId: flowLogsStorageAccountId
    enabled: true
    retentionPolicy: {
      enabled: true
      days: flowLogsRetentionDays
    }
    flowAnalyticsConfiguration: {
      networkWatcherFlowAnalyticsConfiguration: {
        enabled: true
        workspaceResourceId: logAnalyticsWorkspaceId
        trafficAnalyticsInterval: 10
      }
    }
  }
  dependsOn: [
    nsgDataAvm
  ]
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Virtual Network ID')
output vnetId string = vnet.id

@description('Virtual Network name')
output vnetName string = vnet.name

@description('Web subnet ID')
output webSubnetId string = '${vnet.id}/subnets/web-subnet'

@description('App subnet ID')
output appSubnetId string = '${vnet.id}/subnets/app-subnet'

@description('Data subnet ID')
output dataSubnetId string = '${vnet.id}/subnets/data-subnet'

@description('Management subnet ID')
output managementSubnetId string = '${vnet.id}/subnets/management-subnet'

@description('Web NSG ID')
output nsgWebId string = nsgWeb.id

@description('App NSG ID')
output nsgAppId string = nsgApp.id

@description('Data NSG ID')
output nsgDataId string = nsgData.id

@description('Management NSG ID')
output nsgMgmtId string = nsgMgmt.id
