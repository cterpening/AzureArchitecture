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

@description('Log retention in days')
param logRetentionDays int = 30

@description('Databricks SKU (standard or premium)')
param databricksSku string = 'premium'

@description('Owner tag value')
param owner string = 'Data-Team'

@description('Cost center tag value')
param costCenter string = 'DataEngineering'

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
var deltaStorageName = 'stdelta${projectName}${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var nsgName = 'nsg-${projectName}-${environment}-${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${resourceSuffix}'
var databricksWorkspaceName = 'dbw-${projectName}-${environment}-${resourceSuffix}'
var managedRgName = 'rg-${projectName}-dbw-managed-${resourceSuffix}'

// ---------------------------------------------------------------------------
// Log Analytics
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
// Networking for Databricks VNet injection
// ---------------------------------------------------------------------------

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-04-01' = {
  name: nsgName
  location: location
  tags: commonTags
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: ['10.10.0.0/16']
    }
    subnets: [
      {
        name: 'snet-dbw-public-${resourceSuffix}'
        properties: {
          addressPrefix: '10.10.1.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
          delegations: [
            {
              name: 'databricks-public'
              properties: {
                serviceName: 'Microsoft.Databricks/workspaces'
              }
            }
          ]
        }
      }
      {
        name: 'snet-dbw-private-${resourceSuffix}'
        properties: {
          addressPrefix: '10.10.2.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
          delegations: [
            {
              name: 'databricks-private'
              properties: {
                serviceName: 'Microsoft.Databricks/workspaces'
              }
            }
          ]
        }
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// ADLS Gen2 (Delta Lake storage) — Bronze / Silver / Gold containers
// ---------------------------------------------------------------------------

resource deltaStorage 'Microsoft.Storage/storageAccounts@2022-09-01' = {
  name: deltaStorageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    isHnsEnabled: true
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource bronzeContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${deltaStorageName}/default/bronze'
  dependsOn: [deltaStorage]
  properties: {
    publicAccess: 'None'
  }
}

resource silverContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${deltaStorageName}/default/silver'
  dependsOn: [deltaStorage]
  properties: {
    publicAccess: 'None'
  }
}

resource goldContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2022-09-01' = {
  name: '${deltaStorageName}/default/gold'
  dependsOn: [deltaStorage]
  properties: {
    publicAccess: 'None'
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
      family: 'A'
      name: 'standard'
    }
    enablePurgeProtection: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// Azure Databricks Workspace
// ---------------------------------------------------------------------------

// For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.
module databricksWorkspaceAvm 'br/public:avm/res/databricks/workspace:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, databricksWorkspaceName, 'databricksWorkspace')}'
  params: {
    name: databricksWorkspaceName
    location: location
    tags: commonTags
    skuName: databricksSku
    disablePublicIp: false
    managedResourceGroupResourceId: '${subscription().id}/resourceGroups/${managedRgName}'
    customVirtualNetworkResourceId: vnet.id
    customPublicSubnetName: 'snet-dbw-public-${resourceSuffix}'
    customPrivateSubnetName: 'snet-dbw-private-${resourceSuffix}'
    enableTelemetry: enableAvmTelemetry
  }
}

resource databricksWorkspace 'Microsoft.Databricks/workspaces@2023-02-01' existing = {
  name: databricksWorkspaceName
}

// ---------------------------------------------------------------------------
// Diagnostic settings
// ---------------------------------------------------------------------------

resource dbwDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-dbw-${resourceSuffix}'
  scope: databricksWorkspace
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'dbfs'
        enabled: true
      }
      {
        category: 'clusters'
        enabled: true
      }
      {
        category: 'accounts'
        enabled: true
      }
    ]
  }
  dependsOn: [
    databricksWorkspaceAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output databricksWorkspaceId string = databricksWorkspace.id
output databricksWorkspaceUrl string = databricksWorkspace.properties.workspaceUrl
output deltaStorageAccountName string = deltaStorage.name
output deltaStorageDfsEndpoint string = deltaStorage.properties.primaryEndpoints.dfs
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id

@description('Optional Databricks job registration, its managed identity and pipeline configuration.')
param taxiJob {
  identityId: string
  cliVersion: string
  name: string
  clusterId: string
  runAsApplicationId: string
  brokerReceiverObjectId: string?
  configuration: object
}?

module taxiRegistration '../bicep/../taxi-stream/registration.json' = if (taxiJob != null) {
  name: 'register-taxi-stream'
  params: {
    location: location
    workspaceHost: databricksWorkspace.properties.workspaceUrl!
    publisher: loadTextContent('../bicep/../taxi-stream/register.py')
    notebook: loadTextContent('../bicep/../taxi-stream/pipeline.py')
    settings: taxiJob!
  }
}

output taxiJobId int? = taxiJob != null ? taxiRegistration!.outputs.jobId : null

@description('Register a versioned training, evaluation and batch inference job on existing Unity Catalog ML compute.')
param mlopsJob {
  identityId: string
  cliVersion: string
  name: string
  clusterId: string
  runAsApplicationId: string
  configuration: {
    source_table: string
    source_version: int
    max_rows: int
    prediction_table: string
    model_name: string
    experiment: string
    strategy: 'ridge' | 'mean'
    alpha: int
    max_mae: int
    min_improvement: int
  }
}?

module mlopsRegistration '../taxi-stream/registration.json' = if (mlopsJob != null) {
  name: 'register-shipment-mlops'
  params: {
    profile: 'shipment-mlops'
    location: location
    workspaceHost: databricksWorkspace.properties.workspaceUrl!
    publisher: loadTextContent('../taxi-stream/register.py')
    notebook: loadTextContent('../mlops/model_workflow.py')
    settings: mlopsJob!
  }
}
output mlopsJobId int? = mlopsJob == null ? null : mlopsRegistration!.outputs.jobId
