@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Primary Azure region')
param primaryLocation string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('Additional Azure regions for geo-replication')
param replicationLocations array = [
  'westus2'
  'westeurope'
]

@description('Allow public network access to the registry')
param publicNetworkAccessEnabled bool = true

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var registryName = 'acr${projectName}${resourceSuffix}'
var identityName = 'id-${projectName}-registry-${resourceSuffix}'
var cmkKeyName = 'registry-cmk'

// ---------------------------------------------------------------------------
// Log Analytics
// ---------------------------------------------------------------------------

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: primaryLocation
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// ---------------------------------------------------------------------------
// User-Assigned Identity (for CMK access)
// ---------------------------------------------------------------------------

resource registryIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: primaryLocation
  tags: commonTags
}

// ---------------------------------------------------------------------------
// Key Vault Premium (CMK encryption)
// ---------------------------------------------------------------------------

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: primaryLocation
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

resource cmkKey 'Microsoft.KeyVault/vaults/keys@2023-02-01' = {
  name: cmkKeyName
  parent: keyVault
  properties: {
    keySize: 2048
    kty: 'RSA'
    keyOps: [
      'decrypt'
      'encrypt'
      'sign'
      'unwrapKey'
      'verify'
      'wrapKey'
    ]
  }
}

// ---------------------------------------------------------------------------
// Container Registry — Premium with Geo-Replication
// ---------------------------------------------------------------------------

var cryptoServiceRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'e147488a-f6f5-4113-8e2d-b22465e65bf6')

resource keyAccess 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(cmkKey.id, registryIdentity.id, cryptoServiceRole)
  scope: cmkKey
  properties: {
    principalId: registryIdentity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: cryptoServiceRole
  }
}

resource registry 'Microsoft.ContainerRegistry/registries@2023-06-01-preview' = {
  name: registryName
  dependsOn: [keyAccess]
  location: primaryLocation
  tags: commonTags
  sku: {
    name: 'Premium'
  }
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${registryIdentity.id}': {}
    }
  }
  properties: {
    adminUserEnabled: false
    publicNetworkAccess: publicNetworkAccessEnabled ? 'Enabled' : 'Disabled'
    zoneRedundancy: 'Enabled'
    encryption: {
      status: 'enabled'
      keyVaultProperties: {
        keyIdentifier: cmkKey.properties.keyUriWithVersion
        identity: registryIdentity.properties.clientId
      }
    }
    policies: {
      retentionPolicy: {
        status: 'enabled'
        days: 7
      }
      softDeletePolicy: {
        status: 'disabled'
        retentionDays: 7
      }
      exportPolicy: {
        status: 'enabled'
      }
    }
  }
}

// Geo-replication replicas
resource replications 'Microsoft.ContainerRegistry/registries/replications@2023-06-01-preview' = [
  for loc in replicationLocations: {
    name: loc
    parent: registry
    location: loc
    properties: {
      zoneRedundancy: 'Enabled'
      regionEndpointEnabled: true
    }
  }
]

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource acrDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-acr-${resourceSuffix}'
  scope: registry
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ContainerRegistryRepositoryEvents'
        enabled: true
      }
      {
        category: 'ContainerRegistryLoginEvents'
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

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output registryName string = registry.name
output registryLoginServer string = registry.properties.loginServer
output registryId string = registry.id
output userAssignedIdentityId string = registryIdentity.id
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
