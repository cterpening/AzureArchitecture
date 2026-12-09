@description('Project name for resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Cluster reliability level: Bronze, Silver, Gold, Platinum')
@allowed(['Bronze', 'Silver', 'Gold', 'Platinum'])
param reliabilityLevel string = 'Silver'

@description('Primary node type instance count (min 5 for Silver)')
param primaryNodeCount int = 5

@description('Cluster certificate thumbprint (from Key Vault)')
param clusterCertThumbprint string

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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
var storageName = 'st${projectName}${resourceSuffix}'
var clusterName = 'sf-${projectName}-${environment}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
  }
}

var sfClusterManagementEndpoint = 'https://${clusterName}.${location}.cloudapp.azure.com:19080'

// The module makes automatic upgrade wave zero and hierarchical zone upgrades explicit. Service Fabric retains three unused versions when application cleanup is enabled.
module sfClusterAvm 'br/public:avm/res/service-fabric/cluster:0.5.3' = {
  name: 'avm-${uniqueString(deployment().name, clusterName, 'sfCluster')}'
  params: {
    name: clusterName
    location: location
    tags: commonTags
    reliabilityLevel: reliabilityLevel
    upgradeMode: 'Automatic'
    vmImage: 'Windows'
    managementEndpoint: sfClusterManagementEndpoint
    certificate: {
      thumbprint: clusterCertThumbprint
      thumbprintSecondary: clusterCertThumbprint
      x509StoreName: 'My'
    }
    fabricSettings: [
      {
        name: 'Security'
        parameters: [
          {
            name: 'ClusterProtectionLevel'
            value: 'EncryptAndSign'
          }
        ]
      }
    ]
    nodeTypes: [
      {
        name: 'primary'
        vmInstanceCount: primaryNodeCount
        isPrimary: true
        clientConnectionEndpointPort: 19000
        httpGatewayEndpointPort: 19080
        applicationPorts: {
          startPort: 20000
          endPort: 30000
        }
        ephemeralPorts: {
          startPort: 49152
          endPort: 65534
        }
      }
    ]
    diagnosticsStorageAccountConfig: {
      storageAccountName: storageAccount.name
      protectedAccountKeyName: 'StorageAccountKey1'
      blobEndpoint: storageAccount.properties.primaryEndpoints.blob
      queueEndpoint: storageAccount.properties.primaryEndpoints.queue
      tableEndpoint: storageAccount.properties.primaryEndpoints.table
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource sfCluster 'Microsoft.ServiceFabric/clusters@2023-11-01-preview' existing = {
  name: clusterName
}

output clusterName string = sfCluster.name
output clusterEndpoint string = sfClusterManagementEndpoint
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
