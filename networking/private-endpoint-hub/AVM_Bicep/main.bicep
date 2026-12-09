// =============================================================================
// Private Endpoint Hub — Landing Zone Connectivity
// Azure Architecture Center - CAF-aligned Bicep template
// =============================================================================

@description('Project name (lowercase alphanumeric, max 12 chars)')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource name suffix')
param resourceSuffix string = ''

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Platform'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Hub VNet address space')
param hubVnetAddressSpace string = '10.0.0.0/16'

@description('Private endpoint subnet prefix')
param peSubnetPrefix string = '10.0.1.0/24'

@description('DNS resolver inbound subnet prefix')
param dnsInboundSubnetPrefix string = '10.0.2.0/28'

@description('DNS resolver outbound subnet prefix')
param dnsOutboundSubnetPrefix string = '10.0.3.0/28'

@description('Deploy Azure DNS Private Resolver')
param enableDnsResolver bool = true

@description('Manage Blob and Key Vault private DNS zone groups; review existing groups before enabling')
param enableEndpointDnsZoneGroups bool = false

@description('Create the resolver outbound endpoint when the resolver is enabled; does not configure forwarding rules')
param enableDnsOutboundEndpoint bool = false

// =============================================================================
// Variables
// =============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)

var hubVnetName = 'vnet-hub-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'
var dnsResolverName = 'dnspr-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

// Private DNS zones for common services
var privateDnsZones = [
  'privatelink.blob.core.windows.net'
  'privatelink.file.core.windows.net'
  'privatelink.queue.core.windows.net'
  'privatelink.table.core.windows.net'
  'privatelink.vaultcore.azure.net'
  'privatelink.servicebus.windows.net'
  'privatelink.database.windows.net'
  'privatelink.documents.azure.com'
  'privatelink.search.windows.net'
  'privatelink.openai.azure.com'
  'privatelink.azurewebsites.net'
  'privatelink.azurecr.io'
]

// Indices are verified against the corresponding zone names by the offline test.
var blobDnsZoneIndex = 0
var keyVaultDnsZoneIndex = 4

// =============================================================================
// User-Assigned Managed Identity
// =============================================================================

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

// =============================================================================
// Log Analytics
// =============================================================================

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
  }
}

// =============================================================================
// Hub Virtual Network
// =============================================================================

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: hubVnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [hubVnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-privateendpoints'
        properties: {
          addressPrefix: peSubnetPrefix
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
      {
        name: 'snet-dns-inbound'
        properties: {
          addressPrefix: dnsInboundSubnetPrefix
          delegations: [
            {
              name: 'Microsoft.Network.dnsResolvers'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
      {
        name: 'snet-dns-outbound'
        properties: {
          addressPrefix: dnsOutboundSubnetPrefix
          delegations: [
            {
              name: 'Microsoft.Network.dnsResolvers'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
    ]
  }
}

// =============================================================================
// Private DNS Zones
// =============================================================================

resource dnsZones 'Microsoft.Network/privateDnsZones@2020-06-01' = [
  for zone in privateDnsZones: {
    name: zone
    location: 'global'
    tags: commonTags
  }
]

resource dnsZoneHubLinks 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = [
  for (zone, i) in privateDnsZones: {
    name: '${dnsZones[i].name}/link-hub-${replace(zone, '.', '-')}'
    location: 'global'
    properties: {
      registrationEnabled: false
      virtualNetwork: {
        id: hubVnet.id
      }
    }
    dependsOn: [dnsZones[i]]
  }
]

// =============================================================================
// Storage Account with Private Endpoint
// =============================================================================

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  kind: 'StorageV2'
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
  }
}

resource storageBlobPe 'Microsoft.Network/privateEndpoints@2023-09-01' = {
  name: 'pe-${storageName}-blob'
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: '${hubVnet.id}/subnets/snet-privateendpoints'
    }
    privateLinkServiceConnections: [
      {
        name: 'psc-${storageName}-blob'
        properties: {
          privateLinkServiceId: storage.id
          groupIds: ['blob']
        }
      }
    ]
  }
}

// =============================================================================
// Key Vault with Private Endpoint
// =============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: tenant().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
  }
}

resource keyVaultPe 'Microsoft.Network/privateEndpoints@2023-09-01' = {
  name: 'pe-${keyVaultName}'
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: '${hubVnet.id}/subnets/snet-privateendpoints'
    }
    privateLinkServiceConnections: [
      {
        name: 'psc-${keyVaultName}'
        properties: {
          privateLinkServiceId: keyVault.id
          groupIds: ['vault']
        }
      }
    ]
  }
}

resource storageBlobDnsGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-09-01' = if (enableEndpointDnsZoneGroups) {
  parent: storageBlobPe
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'blob'
        properties: {
          privateDnsZoneId: dnsZones[blobDnsZoneIndex].id
        }
      }
    ]
  }
}

resource keyVaultDnsGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-09-01' = if (enableEndpointDnsZoneGroups) {
  parent: keyVaultPe
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'vault'
        properties: {
          privateDnsZoneId: dnsZones[keyVaultDnsZoneIndex].id
        }
      }
    ]
  }
}

// =============================================================================
// DNS Private Resolver (optional)
// =============================================================================

module dnsResolverAvm 'br/public:avm/res/network/dns-resolver:0.5.8' = if (enableDnsResolver) {
  name: 'avm-${uniqueString(deployment().name, dnsResolverName, 'dnsResolver')}'
  params: {
    virtualNetworkResourceId: hubVnet.id
    name: dnsResolverName
    location: location
    tags: commonTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource dnsResolver 'Microsoft.Network/dnsResolvers@2022-07-01' existing = if (enableDnsResolver) {
  name: dnsResolverName
}

resource dnsInboundEndpoint 'Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01' = if (enableDnsResolver) {
  parent: dnsResolver
  name: 'inbound-endpoint'
  location: location
  properties: {
    ipConfigurations: [
      {
        privateIpAllocationMethod: 'Dynamic'
        subnet: {
          id: '${hubVnet.id}/subnets/snet-dns-inbound'
        }
      }
    ]
  }
  dependsOn: [
    dnsResolverAvm
  ]
}

resource dnsOutboundEndpoint 'Microsoft.Network/dnsResolvers/outboundEndpoints@2022-07-01' = if (enableDnsResolver && enableDnsOutboundEndpoint) {
  parent: dnsResolver
  name: 'outbound-endpoint'
  location: location
  properties: {
    subnet: {
      id: '${hubVnet.id}/subnets/snet-dns-outbound'
    }
  }
  dependsOn: [
    dnsResolverAvm
  ]
}

// =============================================================================
// Outputs
// =============================================================================

output hubVnetId string = hubVnet.id
output hubVnetName string = hubVnet.name
output privateEndpointSubnetId string = '${hubVnet.id}/subnets/snet-privateendpoints'
output keyVaultUri string = keyVault.properties.vaultUri
output storageAccountName string = storage.name
output logAnalyticsWorkspaceId string = logAnalytics.id
output identityClientId string = identity.properties.clientId
