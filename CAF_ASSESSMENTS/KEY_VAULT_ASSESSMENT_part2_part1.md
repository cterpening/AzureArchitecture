# Key Vault Assessment - Part 2: Solutions & Implementation

## Complete CAF-Compliant Key Vault Module

### Module: `keyvault-security-module/bicep/main.bicep`

```bicep
targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Key Vault name (must be globally unique)')
param keyVaultName string

@description('Azure region')
param location string = resourceGroup().location

@description('Environment (dev/staging/prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('SKU tier (standard = default, premium = HSM)')
@allowed(['standard', 'premium'])
param skuTier string = environment == 'prod' ? 'premium' : 'standard'

@description('Enable network ACLs (deny by default)')
param enableNetworkRestriction bool = true

@description('Allowed subnet IDs (for service endpoints)')
param allowedSubnetIds array = []

@description('Enable purge protection')
param enablePurgeProtection bool = true

@description('Soft delete retention days')
@minValue(7)
@maxValue(90)
param softDeleteRetentionDays int = 90

@description('Log Analytics workspace ID for diagnostics')
param logAnalyticsWorkspaceId string = ''

@description('Enable diagnostic logging')
param enableDiagnostics bool = true

@description('Enable private endpoint')
param enablePrivateEndpoint bool = false

@description('VNet ID for private endpoint')
param vnetId string = ''

@description('Subnet ID for private endpoint')
param privateEndpointSubnetId string = ''

@description('Tags to apply')
param tags object = {}

// ============================================================================
// VARIABLES
// ============================================================================

var commonTags = union(tags, {
  Environment: environment
  ManagedBy: 'Bicep'
  CAFCompliant: 'true'
  CreatedDate: utcNow('u')
})

// ============================================================================
// RESOURCES: KEY VAULT
// ============================================================================

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      family: 'A'
      name: skuTier
    }
    
    // ====== CRITICAL: Security Protection ======
    enableSoftDelete: true
    softDeleteRetentionInDays: softDeleteRetentionDays
    enablePurgeProtection: enablePurgeProtection  // ← CRITICAL: Prevents unrecoverable deletion
    
    // ====== CRITICAL: Network Isolation ======
    networkAcls: enableNetworkRestriction ? {
      defaultAction: 'Deny'      // Deny all by default
      bypass: 'AzureServices'    // Allow Azure services (App Service, Functions, etc.)
      virtualNetworkRules: [for subnetId in allowedSubnetIds: {
        id: subnetId
      }]
      ipRules: []
    } : {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
    
    // ====== CRITICAL: RBAC Authorization ======
    enableRbacAuthorization: true  // Use RBAC (recommended)
    accessPolicies: []             // No legacy access policies
    
    // ====== Security: Deployment Restrictions ======
    enabledForDeployment: false              // Don't allow VMs to retrieve secrets
    enabledForDiskEncryption: false          // Don't use for disk encryption
    enabledForTemplateDeployment: false      // Don't use in ARM templates
  }
}

// ============================================================================
// RESOURCES: DIAGNOSTIC SETTINGS
// ============================================================================

resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableDiagnostics && !empty(logAnalyticsWorkspaceId)) {
  name: '${keyVaultName}-diagnostics'
  scope: keyVault
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 365  // 1-year retention for audit trail
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        timeGrain: 'PT1M'
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
    ]
  }
}

// ============================================================================
// RESOURCES: PRIVATE ENDPOINT (Optional Network Isolation)
// ============================================================================

resource privateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = if (enablePrivateEndpoint && !empty(privateEndpointSubnetId)) {
  name: 'pe-${keyVaultName}'
  location: location
  tags: commonTags
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'kv-connection'
        properties: {
          privateLinkServiceId: keyVault.id
          groupIds: ['vault']
        }
      }
    ]
  }
}

// ============================================================================
// RESOURCES: PRIVATE DNS ZONE (for private endpoint)
// ============================================================================

resource privateDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = if (enablePrivateEndpoint && !empty(vnetId)) {
  name: 'privatelink.vaultcore.azure.net'
  location: 'global'
  tags: commonTags
}

resource dnsZoneLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = if (enablePrivateEndpoint && !empty(vnetId)) {
  parent: privateDnsZone
  name: 'link-${environment}'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: vnetId
    }
  }
}

resource dnsGroupConfig 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-05-01' = if (enablePrivateEndpoint && !empty(privateEndpointSubnetId)) {
  parent: privateEndpoint
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'config'
        properties: {
          privateDnsZoneId: privateDnsZone.id
        }
      }
    ]
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Key Vault ID')
output keyVaultId string = keyVault.id

@description('Key Vault name')
output keyVaultName string = keyVault.name

@description('Key Vault URI')
output keyVaultUri string = keyVault.properties.vaultUri

@description('Key Vault FQDN')
output keyVaultDnsName string = keyVault.properties.vaultUri

@description('Private endpoint ID (if enabled)')
output privateEndpointId string = enablePrivateEndpoint ? privateEndpoint.id : ''

@description('Private DNS zone ID (if enabled)')
output privateDnsZoneId string = enablePrivateEndpoint ? privateDnsZone.id : ''
```

### RBAC Helper Module

```bicep
param keyVaultId string
param environment string

// ============================================================================
// BUILT-IN ROLE IDS
// ============================================================================

var roleIds = {
  secretsUser: '4633458b-17de-408a-b874-0445c86b69e6'        // Read secrets only
  secretsOfficer: 'b86a8fe4-44ce-4948-aee5-eccb2c155090'      // Full secret management
  certificatesOfficer: 'a4417e6f-fecd-4fbf-acb3-f7172fdfb4e4'  // Certificate management
  keysOfficer: 'e147488a-f6f5-4113-8e2d-b22465e65bf6'         // Key management
}

// ============================================================================
// GRANT ROLE: Secrets User (Read-Only)
// ============================================================================

@description('Principal ID to grant access (e.g., managed identity)')
param principalId string

@description('Role to grant (default: secretsUser)')
@allowed(['secretsUser', 'secretsOfficer', 'certificatesOfficer', 'keysOfficer'])
param roleType string = 'secretsUser'

@description('Principal type')
@allowed(['ServicePrincipal', 'User', 'Group'])
param principalType string = 'ServicePrincipal'

resource roleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: resourceGroup()
  name: guid(keyVaultId, principalId, roleIds[roleType])
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleIds[roleType])
    principalId: principalId
    principalType: principalType
  }
}
```

### Updated Basic Web App with CAF-Compliant Key Vault

```bicep
// Key Vault - CAF Compliant v2.0
resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: deploymentEnvironment == 'prod' ? 'premium' : 'standard'
    }
    tenantId: subscription().tenantId
    
    // CRITICAL FIX #1: Enable purge protection
 