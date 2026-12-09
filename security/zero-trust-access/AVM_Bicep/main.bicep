@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'zero-trust'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param tenantId string = subscription().tenantId

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var vnetName = 'vnet-${workload}-${environment}'
var afwName = 'afw-${workload}-${environment}'
var afwpName = 'afwp-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'
var kvName = 'kv-${workload}-${environment}'
var uidName = 'uid-${workload}-${environment}'
var pipAfwName = 'pip-afw-${workload}-${environment}'
var nsgName = 'nsg-workload-${environment}'

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-06-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.0.0.0/16']
    }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: {
          addressPrefix: '10.0.0.0/26'
        }
      }
      {
        name: 'snet-workload'
        properties: {
          addressPrefix: '10.0.1.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: 'snet-private-endpoints'
        properties: {
          addressPrefix: '10.0.2.0/24'
        }
      }
    ]
  }
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-06-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowAzureLoadBalancerInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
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

resource pipAfw 'Microsoft.Network/publicIPAddresses@2023-06-01' = {
  name: pipAfwName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  zones: ['1', '2', '3']
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

// Firewall threat intelligence defaults to Alert with an empty allowlist. For enabled Firewall Insights the module uses 365-day retention unless the starter specifies another value.
module afwPolicyAvm 'br/public:avm/res/network/firewall-policy:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, afwpName, 'afwPolicy')}'
  params: {
    threatIntelMode: 'Alert'
    tier: 'Premium'
    insightsIsEnabled: true
    defaultWorkspaceResourceId: law.id
    workspaces: []
    name: afwpName
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource afwPolicy 'Microsoft.Network/firewallPolicies@2023-06-01' existing = {
  name: afwpName
}

resource afw 'Microsoft.Network/azureFirewalls@2023-06-01' = {
  name: afwName
  location: location
  tags: tags
  zones: ['1', '2', '3']
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Premium'
    }
    firewallPolicy: {
      id: afwPolicy.id
    }
    ipConfigurations: [
      {
        name: 'ipconfig'
        properties: {
          subnet: {
            id: '${vnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: pipAfw.id
          }
        }
      }
    ]
  }
  dependsOn: [
    afwPolicyAvm
  ]
}

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    publicNetworkAccess: 'Disabled'
    enableRbacAuthorization: true
  }
}

resource uid 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: uidName
  location: location
  tags: tags
}

resource diagNsg 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-nsg'
  scope: nsg
  properties: {
    workspaceId: law.id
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
}

resource diagKv 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-kv'
  scope: kv
  properties: {
    workspaceId: law.id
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

output firewallPrivateIp string = afw.properties.ipConfigurations[0].properties.privateIPAddress
output uidPrincipalId string = uid.properties.principalId
