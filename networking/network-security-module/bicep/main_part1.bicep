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

@description('Enable NSG flow logs')
param enableFlowLogs bool = true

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

var commonTags = union(tags, {
  Environment: environment
  Workload: workloadName
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
  CreatedDate: utcNow('u')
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
    ddosProtectionPlan: enableDdosProtection && !empty(ddosProtectionPlanId) ? {
      id: ddosProtectionPlanId
    } : null
    subnets: [
      {
        name: 'web-subnet'
        properties: {
          addressPrefix: webSubnetPrefix
          networkSecurityGroup: {
            id: nsgWeb.id
          }
          serviceEndpoints: enableServiceEndpoints ? [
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
          ] : []
        }
      }
      {
        name: 'app-subnet'
        properties: {
          addressPrefix: appSubnetPrefix
          networkSecurityGroup: {
            id: nsgApp.id
          }
          serviceEndpoints: enableServiceEndpoints ? [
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
          ] : []
        }
      }
      {
        name: 'data-subnet'
        properties: {
          addressPrefix: dataSubnetPrefix
          networkSecurityGroup: {
            id: nsgData.id
          }
          serviceEndpoints: enableServiceEndpoints ? [
            {
              service: 'Microsoft.Storage'
            }
            {
              service: 'Microsoft.Sql'
            }
            {
              service: 'Microsoft.KeyVault'
            }
          ] : []
        }
      }
      {
        name: 'management-subnet'
        properties: {
          addressPrefix: managementSubnetPrefix
          networkSecurityGroup: {
            id: nsgMgmt.id
          }
          serviceEndpoints: enableServiceEndpoints ? [
            {
              service: 'Microsoft.KeyVault'
            }
          ] : []
        }
      }
    ]
  }
}

// ============================================================================
// NETWORK SECURITY GROUPS - WEB TIER
// ============================================================================
// Allow: HTTP/HTTPS from internet, communication to app tier
// Deny: All RDP/SSH, data tier direct access

resource nsgWeb 'Microsoft.Network/networkSecurityGroups@2023-05-01' = {
  name: nsgWebName
  location: location
  tags: commonTags
  properties: {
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
          access: 'Allow'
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
          access: 'Allow'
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
          destinationPortRange: '