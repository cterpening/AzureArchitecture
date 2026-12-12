// =============================================================================
// Azure Virtual Desktop Enterprise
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
param owner string = 'IT-Team'

@description('Cost center tag value')
param costCenter string = 'IT'

@description('Log Analytics retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('VNet address space')
param vnetAddressSpace string = '10.20.0.0/16'

@description('Session host subnet prefix')
param sessionHostSubnetPrefix string = '10.20.1.0/24'

@description('Host pool type')
@allowed(['Pooled', 'Personal'])
param hostPoolType string = 'Pooled'

@description('Load balancing type')
@allowed(['BreadthFirst', 'DepthFirst'])
param loadBalancerType string = 'BreadthFirst'

@description('Max sessions per host')
param maxSessionsAllowed int = 10

@description('Session host count')
param sessionHostCount int = 2

@description('Session host VM size')
param sessionHostSize string = 'Standard_D4s_v4'

@description('Optional pinned ArcGIS Pro image and Entra group assigned to the GIS desktop.')
param arcgisPro { gallery_image_version_id: string, desktop_group_object_id: string, vm_size: string? }?
var imageSegments = split(toLower(arcgisPro.?gallery_image_version_id ?? ''), '/')
var versionParts = split(last(imageSegments), '.')
var numericVersion = length(versionParts) == 3 && reduce(versionParts, true, (valid, part) =>
  valid && !empty(part) && reduce(range(0, length(part)), true, (digits, i) => digits && contains('0123456789', substring(part, i, 1))))
var galleryTypeSegments = [
  ''
  'subscriptions'
  '*'
  'resourcegroups'
  '*'
  'providers'
  'microsoft.compute'
  'galleries'
  '*'
  'images'
  '*'
  'versions'
  '*'
]
var galleryPathMatches = reduce(range(0, length(galleryTypeSegments)), true, (matches, i) =>
  matches && (galleryTypeSegments[i] == '*' ? !empty(imageSegments[?i]) : galleryTypeSegments[i] == imageSegments[?i]))
var validGalleryVersion = length(imageSegments) == length(galleryTypeSegments) && galleryPathMatches && numericVersion

resource gisUsers 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (arcgisPro != null) {
  scope: appGroup
  name: guid(appGroup.id, arcgisPro!.desktop_group_object_id, '1d18fff3-a72a-46b5-b4a9-0b38a3cd7e63')
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1d18fff3-a72a-46b5-b4a9-0b38a3cd7e63'), principalId: arcgisPro!.desktop_group_object_id, principalType: 'Group' }
}

@description('Local admin username')
param adminUsername string = 'avdadmin'

@description('Local admin password')
@secure()
param adminPassword string

@description('Current UTC time for registration token expiry (do not override)')
param utcValue string = utcNow()

// =============================================================================
// Variables
// =============================================================================

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)

var workspaceName = 'avdws-${projectName}-${environment}-${shortSuffix}'
var hostPoolName = 'avdhp-${projectName}-${environment}-${shortSuffix}'
var appGroupName = 'avdag-${projectName}-${environment}-${shortSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${shortSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${shortSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${shortSuffix}'
var identityName = 'id-${projectName}-${environment}-${shortSuffix}'
var storageName = 'st${projectName}${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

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
// VNet + Session Host Subnet
// =============================================================================

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressSpace]
    }
    subnets: [
      {
        name: 'snet-sessionhosts'
        properties: {
          addressPrefix: sessionHostSubnetPrefix
        }
      }
    ]
  }
}

// =============================================================================
// Key Vault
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
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// =============================================================================
// Storage for FSLogix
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
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// =============================================================================
// AVD Host Pool
// =============================================================================

// The AVD module retains the original 30-day token, omits custom RDP settings, and uses the standard agent update policy. It explicitly sends the service defaults for public access, validation, and UDP transport.
module hostPoolAvm 'br/public:avm/res/desktop-virtualization/host-pool:0.8.2' = {
  name: 'avm-${uniqueString(deployment().name, hostPoolName, 'hostPool')}'
  params: {
    customRdpProperty: ''
    agentUpdate: { type: 'Default' }
    baseTime: utcValue
    tokenValidityLength: 'P30D'
    name: hostPoolName
    location: location
    tags: commonTags
    hostPoolType: hostPoolType
    loadBalancerType: loadBalancerType
    preferredAppGroupType: 'Desktop'
    maxSessionLimit: maxSessionsAllowed
    enableTelemetry: enableAvmTelemetry
  }
}

resource hostPool 'Microsoft.DesktopVirtualization/hostPools@2023-09-05' existing = {
  name: hostPoolName
}

// =============================================================================
// AVD Application Group
// =============================================================================

resource appGroup 'Microsoft.DesktopVirtualization/applicationGroups@2023-09-05' = {
  name: appGroupName
  location: location
  tags: commonTags
  properties: {
    hostPoolArmPath: hostPool.id
    applicationGroupType: 'Desktop'
    friendlyName: 'Full Desktop'
    description: 'Full desktop application group'
  }
  dependsOn: [
    hostPoolAvm
  ]
}

// =============================================================================
// AVD Workspace
// =============================================================================

resource workspace 'Microsoft.DesktopVirtualization/workspaces@2023-09-05' = {
  name: workspaceName
  location: location
  tags: commonTags
  properties: {
    friendlyName: '${projectName} Virtual Desktop'
    description: 'Azure Virtual Desktop workspace'
    applicationGroupReferences: [appGroup.id]
  }
}

// =============================================================================
// Session Host VMs
// =============================================================================

resource nics 'Microsoft.Network/networkInterfaces@2023-09-01' = [
  for i in range(0, sessionHostCount): {
    name: 'nic-avd-${padLeft(i + 1, 2, '0')}-${shortSuffix}'
    location: location
    tags: commonTags
    properties: {
      ipConfigurations: [
        {
          name: 'internal'
          properties: {
            subnet: {
              id: '${vnet.id}/subnets/snet-sessionhosts'
            }
            privateIPAllocationMethod: 'Dynamic'
          }
        }
      ]
    }
  }
]

resource sessionHosts 'Microsoft.Compute/virtualMachines@2023-09-01' = [
  for i in range(0, sessionHostCount): {
    name: 'vm-avd-${padLeft(i + 1, 2, '0')}-${shortSuffix}'
    location: location
    tags: commonTags
    identity: {
      type: 'UserAssigned'
      userAssignedIdentities: {
        '${identity.id}': {}
      }
    }
    properties: {
      hardwareProfile: {
        vmSize: arcgisPro == null ? sessionHostSize : (arcgisPro.?vm_size ?? 'Standard_NV12ads_A10_v5')
      }
      ...(arcgisPro != null ? { licenseType: 'Windows_Client' } : {})
      osProfile: {
        computerName: 'avd${padLeft(i + 1, 2, '0')}'
        adminUsername: adminUsername
        adminPassword: adminPassword
      }
      storageProfile: {
        imageReference: arcgisPro != null ? { id: validGalleryVersion ? arcgisPro!.gallery_image_version_id : fail('Pin the Azure Compute Gallery image version containing ArcGIS Pro.') } : {
          publisher: 'MicrosoftWindowsDesktop'
          offer: 'windows-11'
          sku: 'win11-25h2-avd'
          version: 'latest'
        }
        osDisk: {
          name: 'osdisk-avd-${padLeft(i + 1, 2, '0')}-${shortSuffix}'
          caching: 'ReadWrite'
          managedDisk: {
            storageAccountType: 'Premium_LRS'
          }
          createOption: 'FromImage'
        }
      }
      networkProfile: {
        networkInterfaces: [
          {
            id: nics[i].id
          }
        ]
      }
    }
    dependsOn: [nics[i]]
  }
]

// =============================================================================
// Outputs
// =============================================================================

output hostPoolId string = hostPool.id
output appGroupId string = appGroup.id
output workspaceId string = workspace.id
output storageAccountName string = storage.name
output keyVaultUri string = keyVault.properties.vaultUri
output identityClientId string = identity.properties.clientId
output logAnalyticsWorkspaceId string = logAnalytics.id
