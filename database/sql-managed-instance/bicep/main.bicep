// =============================================================================
// Azure SQL Managed Instance
// =============================================================================

@minLength(2)
@maxLength(12)
param projectName string
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'
param location string = resourceGroup().location
param resourceSuffix string = ''
param owner string = 'Database-Team'
param costCenter string = 'Database'
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
param vnetAddressSpace string = '10.40.0.0/16'
param sqlmiSubnetPrefix string = '10.40.0.0/24'
param sqlmiAdminLogin string = 'sqladmin'
@secure()
param sqlmiAdminPassword string
param sqlmiSku string = 'GP_Gen5'
param sqlmiVcores int = 4
param sqlmiStorageSizeGb int = 32

var suffix = resourceSuffix != '' ? resourceSuffix : uniqueString(resourceGroup().id)
var shortSuffix = take(suffix, 6)
var sqlmiName = 'sqlmi-${projectName}-${environment}-${shortSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${shortSuffix}'
var kvName = 'kv-${projectName}-${environment}-${shortSuffix}'
var logName = 'log-${projectName}-${environment}-${shortSuffix}'
var idName = 'id-${projectName}-${environment}-${shortSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: idName
  location: location
  tags: commonTags
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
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
        name: 'snet-sqlmi'
        properties: {
          addressPrefix: sqlmiSubnetPrefix
          delegations: [
            {
              name: 'sqlmi-delegation'
              properties: {
                serviceName: 'Microsoft.Sql/managedInstances'
              }
            }
          ]
        }
      }
    ]
  }
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: 'nsg-snet-sqlmi'
  location: location
  tags: commonTags
}

resource sqlmi 'Microsoft.Sql/managedInstances@2023-05-01-preview' = {
  name: sqlmiName
  location: location
  tags: commonTags
  sku: {
    name: sqlmiSku
  }
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    administratorLogin: sqlmiAdminLogin
    administratorLoginPassword: sqlmiAdminPassword
    subnetId: '${vnet.id}/subnets/snet-sqlmi'
    vCores: sqlmiVcores
    storageSizeInGB: sqlmiStorageSizeGb
    licenseType: 'LicenseIncluded'
    publicDataEndpointEnabled: false
  }
}

output sqlmiFqdn string = sqlmi.properties.fullyQualifiedDomainName
output sqlmiId string = sqlmi.id
output keyVaultUri string = keyVault.properties.vaultUri
