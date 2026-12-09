targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Standard parameters
// ---------------------------------------------------------------------------

@description('Project name used for resource naming (lowercase alphanumeric, max 12 chars)')
@minLength(3)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Suffix for unique resource names')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 90

@description('Additional tags merged onto every resource')
param tags object = {}

@description('Owner team responsible for this workload')
param owner string = 'Security-Team'

@description('Cost center for billing allocation')
param costCenter string = 'Security'

// ---------------------------------------------------------------------------
// Network parameters
// ---------------------------------------------------------------------------

@description('Address space for the hub virtual network')
param hubVnetAddressPrefix string = '10.0.0.0/16'

@description('Subnet prefix for AzureFirewallSubnet')
param firewallSubnetPrefix string = '10.0.1.0/26'

@description('Subnet prefix for AzureFirewallManagementSubnet')
param firewallMgmtSubnetPrefix string = '10.0.1.64/26'

@description('Subnet prefix for AzureBastionSubnet')
param bastionSubnetPrefix string = '10.0.2.0/26'

@description('Subnet prefix for the workload subnet')
param workloadSubnetPrefix string = '10.0.3.0/24'

@description('Subnet prefix for the management subnet')
param managementSubnetPrefix string = '10.0.4.0/24'

// ---------------------------------------------------------------------------
// Firewall parameters
// ---------------------------------------------------------------------------

@description('Azure Firewall SKU tier')
@allowed(['Basic', 'Standard', 'Premium'])
param firewallSkuTier string = 'Premium'

@description('Availability zones for Firewall and Public IPs')
param firewallAvailabilityZones array = ['1', '2', '3']

@description('Enable IDPS on the Firewall Policy (Premium only)')
param enableIdps bool = true

@description('IDPS mode: Off, Alert, or Deny')
@allowed(['Off', 'Alert', 'Deny'])
param idpsMode string = 'Alert'

@description('Enable DNS proxy on Firewall (required for FQDN rules in network rules)')
param enableDnsProxy bool = true

@description('Enable Azure Bastion for secure VM access')
param enableBastion bool = true

@description('Azure Bastion SKU')
@allowed(['Basic', 'Standard'])
param bastionSku string = 'Basic'

// ---------------------------------------------------------------------------
// Variables (CAF naming)
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
})

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var firewallPipName = 'pip-afw-${projectName}-${environment}-${resourceSuffix}'
var firewallMgmtPipName = 'pip-afwm-${projectName}-${environment}-${resourceSuffix}'
var firewallPolicyName = 'afwp-${projectName}-${environment}-${resourceSuffix}'
var firewallName = 'afw-${projectName}-${environment}-${resourceSuffix}'
var bastionPipName = 'pip-bas-${projectName}-${environment}-${resourceSuffix}'
var bastionName = 'bas-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${resourceSuffix}'
var hubVnetName = 'vnet-hub-${projectName}-${environment}-${resourceSuffix}'
var identityName = 'id-${projectName}-${environment}-${resourceSuffix}'
var routeTableName = 'rt-${projectName}-${environment}-${resourceSuffix}'
var nsgWorkloadName = 'nsg-workload-${projectName}-${environment}-${resourceSuffix}'
var nsgMgmtName = 'nsg-mgmt-${projectName}-${environment}-${resourceSuffix}'

// ---------------------------------------------------------------------------
// User-assigned Managed Identity
// ---------------------------------------------------------------------------

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// Key Vault
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      name: 'premium'
      family: 'A'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      ipRules: []
      virtualNetworkRules: []
    }
  }
}

resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-kv-${projectName}-${environment}'
  scope: keyVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      { category: 'AuditEvent', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// ---------------------------------------------------------------------------
// Hub Virtual Network — subnets defined without route table to break cycle.
// Route table associations are added via separate child subnet resources
// after the Firewall (and its private IP) is known.
// ---------------------------------------------------------------------------

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-06-01' = {
  name: hubVnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [hubVnetAddressPrefix]
    }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: firewallSubnetPrefix
        }
      }
      {
        name: 'AzureFirewallManagementSubnet'
        properties: {
          addressPrefix: firewallMgmtSubnetPrefix
        }
      }
      {
        // Workload subnet — NSG only at VNet definition time.
        // Route table association applied by snetWorkload child resource below.
        name: 'snet-workload'
        properties: {
          addressPrefix: workloadSubnetPrefix
          networkSecurityGroup: { id: nsgWorkload.id }
        }
      }
      {
        // Management subnet — NSG only at VNet definition time.
        // Route table association applied by snetManagement child resource below.
        name: 'snet-management'
        properties: {
          addressPrefix: managementSubnetPrefix
          networkSecurityGroup: { id: nsgMgmt.id }
        }
      }
    ]
  }
}

// Bastion subnet (conditional)
resource bastionSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-06-01' = if (enableBastion) {
  parent: hubVnet
  name: 'AzureBastionSubnet'
  properties: {
    addressPrefix: bastionSubnetPrefix
  }
  dependsOn: [snetManagement]
}

// Workload subnet — add route table after Firewall private IP is known
resource snetWorkload 'Microsoft.Network/virtualNetworks/subnets@2023-06-01' = {
  parent: hubVnet
  name: 'snet-workload'
  properties: {
    addressPrefix: workloadSubnetPrefix
    networkSecurityGroup: { id: nsgWorkload.id }
    routeTable: { id: workloadRouteTable.id }
  }
  dependsOn: [firewall, firewallAvm]
}

// Management subnet — add route table after Firewall private IP is known
resource snetManagement 'Microsoft.Network/virtualNetworks/subnets@2023-06-01' = {
  parent: hubVnet
  name: 'snet-management'
  properties: {
    addressPrefix: managementSubnetPrefix
    networkSecurityGroup: { id: nsgMgmt.id }
    routeTable: { id: workloadRouteTable.id }
  }
  dependsOn: [snetWorkload, firewall, firewallAvm]
}

// ---------------------------------------------------------------------------
// NSGs
// ---------------------------------------------------------------------------

resource nsgWorkload 'Microsoft.Network/networkSecurityGroups@2023-06-01' = {
  name: nsgWorkloadName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowAzureLoadBalancer'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource nsgMgmt 'Microsoft.Network/networkSecurityGroups@2023-06-01' = {
  name: nsgMgmtName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowBastionInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: ['3389', '22']
          sourceAddressPrefix: bastionSubnetPrefix
          destinationAddressPrefix: managementSubnetPrefix
        }
      }
      {
        name: 'DenyInternetInbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Route Table — created without routes to avoid circular dependency.
// The default route is added as a child resource after Firewall is deployed.
// ---------------------------------------------------------------------------

resource workloadRouteTable 'Microsoft.Network/routeTables@2023-06-01' = {
  name: routeTableName
  location: location
  tags: commonTags
  properties: {
    disableBgpRoutePropagation: true
  }
}

// Default route — added after Firewall exists (Bicep infers dependency from firewall property reference)
resource defaultRoute 'Microsoft.Network/routeTables/routes@2023-06-01' = {
  parent: workloadRouteTable
  name: 'DefaultToFirewall'
  properties: {
    addressPrefix: '0.0.0.0/0'
    nextHopType: 'VirtualAppliance'
    nextHopIpAddress: firewall.properties.ipConfigurations[0].properties.privateIPAddress
  }
  dependsOn: [
    firewallAvm
  ]
}

// ---------------------------------------------------------------------------
// Public IPs
// ---------------------------------------------------------------------------

resource firewallPip 'Microsoft.Network/publicIPAddresses@2023-06-01' = {
  name: firewallPipName
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  zones: firewallAvailabilityZones
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource firewallMgmtPip 'Microsoft.Network/publicIPAddresses@2023-06-01' = {
  name: firewallMgmtPipName
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  zones: firewallAvailabilityZones
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource bastionPip 'Microsoft.Network/publicIPAddresses@2023-06-01' = if (enableBastion) {
  name: bastionPipName
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// ---------------------------------------------------------------------------
// Firewall Policy
// ---------------------------------------------------------------------------

resource firewallPolicy 'Microsoft.Network/firewallPolicies@2023-06-01' = {
  name: firewallPolicyName
  location: location
  tags: commonTags
  properties: {
    sku: {
      tier: firewallSkuTier
    }
    dnsSettings: enableDnsProxy
      ? {
          enableProxy: true
          servers: []
        }
      : null
    intrusionDetection: (enableIdps && firewallSkuTier == 'Premium')
      ? {
          mode: idpsMode
        }
      : null
  }
}

// Baseline rule collection group
resource ruleCollectionGroup 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2023-06-01' = {
  parent: firewallPolicy
  name: 'rcg-baseline'
  properties: {
    priority: 100
    ruleCollections: [
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'arc-allow-windows-update'
        priority: 200
        action: { type: 'Allow' }
        rules: [
          {
            ruleType: 'ApplicationRule'
            name: 'AllowWindowsUpdate'
            sourceAddresses: [workloadSubnetPrefix, managementSubnetPrefix]
            targetFqdns: [
              '*.windowsupdate.microsoft.com'
              '*.update.microsoft.com'
              '*.windowsupdate.com'
              '*.microsoft.com'
              '*.msftconnecttest.com'
            ]
            protocols: [
              { protocolType: 'Https', port: 443 }
              { protocolType: 'Http', port: 80 }
            ]
          }
        ]
      }
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'nrc-allow-dns'
        priority: 100
        action: { type: 'Allow' }
        rules: [
          {
            ruleType: 'NetworkRule'
            name: 'AllowDNS'
            ipProtocols: ['UDP', 'TCP']
            sourceAddresses: [workloadSubnetPrefix, managementSubnetPrefix]
            destinationAddresses: ['168.63.129.16', '1.1.1.1']
            destinationPorts: ['53']
          }
        ]
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Azure Firewall
// ---------------------------------------------------------------------------

// For fresh deployments the firewall module names its nested IP configurations after their attached public IP resources. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. The module retains the original subnets, rule placement and public IPs.
module firewallAvm 'br/public:avm/res/network/azure-firewall:0.11.1' = {
  name: 'avm-${uniqueString(deployment().name, firewallName, 'firewall')}'
  params: {
    azureSkuTier: firewallSkuTier
    availabilityZones: map(firewallAvailabilityZones, z => int(z))
    threatIntelMode: 'Alert'
    firewallPolicyId: firewallPolicy.id
    virtualNetworkResourceId: hubVnet.id
    publicIPResourceID: firewallPip.id
    managementIPResourceID: firewallMgmtPip.id
    enableManagementNic: true
    name: firewallName
    location: location
    tags: commonTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource firewall 'Microsoft.Network/azureFirewalls@2023-06-01' existing = {
  name: firewallName
}

resource firewallDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-afw-${projectName}-${environment}'
  scope: firewall
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      { category: 'AzureFirewallApplicationRule', enabled: true }
      { category: 'AzureFirewallNetworkRule', enabled: true }
      { category: 'AzureFirewallDnsProxy', enabled: true }
      { category: 'AZFWIdpsSignature', enabled: true }
      { category: 'AZFWThreatIntel', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
  dependsOn: [
    firewallAvm
  ]
}

// ---------------------------------------------------------------------------
// Azure Bastion
// ---------------------------------------------------------------------------

resource bastion 'Microsoft.Network/bastionHosts@2023-06-01' = if (enableBastion) {
  name: bastionName
  location: location
  tags: commonTags
  sku: { name: bastionSku }
  properties: {
    ipConfigurations: [
      {
        name: 'bastion-ipconfig'
        properties: {
          subnet: { id: bastionSubnet.id }
          publicIPAddress: { id: bastionPip.id }
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output resourceGroupName string = resourceGroup().name
output hubVnetId string = hubVnet.id
output firewallId string = firewall.id
output firewallName string = firewall.name
output firewallPrivateIp string = firewall.properties.ipConfigurations[0].properties.privateIPAddress
output firewallPublicIp string = firewallPip.properties.ipAddress
output firewallPolicyId string = firewallPolicy.id
output keyVaultId string = keyVault.id
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
output managedIdentityId string = identity.id
output managedIdentityPrincipalId string = identity.properties.principalId
