// Batch Processing with Azure Batch - Bicep Template
// Source: https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/batch/batch-processing

@description('The Azure region where resources will be deployed')
param location string = resourceGroup().location

@description('Environment name (e.g., dev, staging, prod)')
@maxLength(10)
param environment string

@description('Project name used for resource naming')
@maxLength(10)
param projectName string

@description('Tags to apply to all resources')
param tags object = {}

@description('Batch account name')
param batchAccountName string = 'batch${uniqueString(resourceGroup().id)}'

@description('Storage account name for batch data')
@minLength(3)
@maxLength(24)
param storageAccountName string = 'st${uniqueString(resourceGroup().id)}'

@description('Storage account SKU')
@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
  'Premium_LRS'
])
param storageAccountSku string = 'Standard_LRS'

@description('Batch pool name')
param poolName string = 'batch-pool'

@description('VM size for batch pool nodes')
param vmSize string = 'Standard_D2s_v3'

@description('Number of dedicated nodes in the pool')
@minValue(0)
@maxValue(100)
param dedicatedNodes int = 2

@description('Number of low-priority nodes in the pool')
@minValue(0)
@maxValue(100)
param lowPriorityNodes int = 0

@description('Enable auto-scaling for the batch pool')
param enableAutoScale bool = false

@description('Auto-scale formula')
param autoScaleFormula string = '''
startingNumberOfVMs = 1;
maxNumberofVMs = 10;
pendingTaskSamplePercent = $PendingTasks.GetSamplePercent(180 * TimeInterval_Second);
pendingTaskSamples = pendingTaskSamplePercent < 70 ? startingNumberOfVMs : avg($PendingTasks.GetSample(180 * TimeInterval_Second));
$TargetDedicatedNodes=min(maxNumberofVMs, pendingTaskSamples);
$NodeDeallocationOption = taskcompletion;
'''

@description('Auto-scale evaluation interval in minutes')
@minValue(5)
@maxValue(168)
param autoScaleEvaluationInterval int = 15

@description('Enable virtual network integration')
param enableVnet bool = true

@description('Virtual network address prefix')
param vnetAddressPrefix string = '10.0.0.0/16'

@description('Batch subnet address prefix')
param batchSubnetPrefix string = '10.0.1.0/24'

@description('Enable Key Vault for secrets management')
param enableKeyVault bool = true

@description('Key Vault SKU')
@allowed([
  'standard'
  'premium'
])
param keyVaultSku string = 'standard'

@description('Enable Container Registry')
param enableContainerRegistry bool = false

@description('Container Registry SKU')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param containerRegistrySku string = 'Standard'

@description('Enable monitoring and diagnostics')
param enableMonitoring bool = true

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Enable Application Insights')
param enableAppInsights bool = true

@description('Enable start task on pool nodes')
param enableStartTask bool = false

@description('OS type for batch pool')
@allowed([
  'Linux'
  'Windows'
])
param osType string = 'Linux'

@description('Start task command line for the selected operating system')
param startTaskCommand string = osType == 'Linux'
  ? '/bin/bash -c "echo Starting node setup"'
  : 'cmd /c echo Starting node setup'

// Variables
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  Architecture: 'Batch Processing'
})

var keyVaultName = 'kv-${projectName}-${environment}-${uniqueString(resourceGroup().id)}'
var containerRegistryName = 'cr${projectName}${environment}${uniqueString(resourceGroup().id)}'
var logAnalyticsName = 'log-${projectName}-${environment}-${uniqueString(resourceGroup().id)}'
var appInsightsName = 'appi-${projectName}-${environment}-${uniqueString(resourceGroup().id)}'
var vnetName = 'vnet-${projectName}-${environment}'
var batchSubnetName = 'snet-batch'
var nsgName = 'nsg-${projectName}-batch-${environment}'

var poolImages = {
  Linux: {
    imageReference: {
      publisher: 'Canonical'
      offer: 'ubuntu-24_04-lts'
      sku: 'server'
      version: 'latest'
    }
    nodeAgentSkuId: 'batch.node.ubuntu 24.04'
  }
  Windows: {
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2022-datacenter'
      version: 'latest'
    }
    nodeAgentSkuId: 'batch.node.windows amd64'
  }
}

// Storage Account for Batch
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  sku: {
    name: storageAccountSku
  }
  kind: 'StorageV2'
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
    encryption: {
      services: {
        blob: {
          enabled: true
        }
        file: {
          enabled: true
        }
      }
      keySource: 'Microsoft.Storage'
    }
  }
}

// Blob containers
resource inputContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/input'
  properties: {
    publicAccess: 'None'
  }
}

resource outputContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/output'
  properties: {
    publicAccess: 'None'
  }
}

resource applicationsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/applications'
  properties: {
    publicAccess: 'None'
  }
}

// Virtual Network (conditional)
resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = if (enableVnet) {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressPrefix
      ]
    }
    subnets: [
      {
        name: batchSubnetName
        properties: {
          addressPrefix: batchSubnetPrefix
          networkSecurityGroup: {
            id: nsg.id
          }
          serviceEndpoints: [
            {
              service: 'Microsoft.Storage'
            }
            {
              service: 'Microsoft.KeyVault'
            }
          ]
        }
      }
    ]
  }
}

// Network Security Group
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-05-01' = if (enableVnet) {
  name: nsgName
  location: location
  tags: commonTags
  properties: {
    securityRules: [
      {
        name: 'AllowBatchNodeManagement'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '29876-29877'
          sourceAddressPrefix: 'BatchNodeManagement'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowAzureLoadBalancer'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 4096
          direction: 'Inbound'
        }
      }
    ]
  }
}

// Key Vault (conditional)
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = if (enableKeyVault) {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    sku: {
      family: 'A'
      name: keyVaultSku
    }
    tenantId: subscription().tenantId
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

// Store storage account key in Key Vault
resource storageKeySecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = if (enableKeyVault) {
  parent: keyVault
  name: 'storage-account-key'
  properties: {
    value: storageAccount.listKeys().keys[0].value
  }
}

// Container Registry (conditional)
resource containerRegistry 'Microsoft.ContainerRegistry/registries@2023-07-01' = if (enableContainerRegistry) {
  name: containerRegistryName
  location: location
  tags: commonTags
  sku: {
    name: containerRegistrySku
  }
  properties: {
    adminUserEnabled: true
    publicNetworkAccess: 'Enabled'
    networkRuleBypassOptions: 'AzureServices'
  }
}

// Log Analytics Workspace (conditional)
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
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

// Application Insights (conditional)
resource appInsights 'Microsoft.Insights/components@2020-02-02' = if (enableAppInsights && enableMonitoring) {
  name: appInsightsName
  location: location
  tags: commonTags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: enableMonitoring ? logAnalytics.id : null
    RetentionInDays: 90
  }
}

// Batch Account
// The Batch module retains service-managed encryption and StorageKeys for automatic storage when the original uses those defaults.
module batchAccountAvm 'br/public:avm/res/batch/batch-account:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, batchAccountName, 'batchAccount')}'
  params: {
    storageAccountResourceId: storageAccount.id
    name: batchAccountName
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    poolAllocationMode: 'BatchService'
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource batchAccount 'Microsoft.Batch/batchAccounts@2024-02-01' existing = {
  name: batchAccountName
}

// Batch Pool
@description('Configure a Linux Batch identity and private input and control containers for fixed-record reconciliation.')
param enableMainframeBatch bool = false

var ledgerIdentityName = 'id-ledger-${projectName}-${environment}'
module ledgerAccess '../bicep/ledger-access.bicep' = if (enableMainframeBatch) {
  name: 'ledger-access'
  params: {
    storageName: storageAccount.name
    identityName: toLower(osType) == 'linux' ? ledgerIdentityName : fail('Use a Linux Batch pool for reconciliation.')
    location: location
    tags: commonTags
  }
}
resource batchPool 'Microsoft.Batch/batchAccounts/pools@2024-02-01' = {
  parent: batchAccount
  name: poolName
  identity: enableMainframeBatch ? {
    type: 'UserAssigned'
    userAssignedIdentities: { '${resourceId('Microsoft.ManagedIdentity/userAssignedIdentities', ledgerIdentityName)}': {} }
  } : null
  properties: {
    vmSize: vmSize
    deploymentConfiguration: {
      virtualMachineConfiguration: poolImages[osType]
    }
    scaleSettings: enableAutoScale
      ? {
          autoScale: {
            evaluationInterval: 'PT${autoScaleEvaluationInterval}M'
            formula: autoScaleFormula
          }
        }
      : {
          fixedScale: {
            targetDedicatedNodes: dedicatedNodes
            targetLowPriorityNodes: lowPriorityNodes
            resizeTimeout: 'PT15M'
          }
        }
    networkConfiguration: enableVnet
      ? {
          subnetId: vnet.properties.subnets[0].id
          publicIPAddressConfiguration: {
            provision: 'NoPublicIPAddresses'
          }
        }
      : null
    startTask: enableStartTask
      ? {
          commandLine: startTaskCommand
          waitForSuccess: true
          userIdentity: {
            autoUser: {
              elevationLevel: 'Admin'
              scope: 'Pool'
            }
          }
        }
      : null
  }
  dependsOn: [
    batchAccountAvm
    ledgerAccess
  ]
}

// Diagnostic Settings for Batch Account
resource batchDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'batch-diagnostics'
  scope: batchAccount
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'ServiceLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
  dependsOn: [
    batchAccountAvm
  ]
}

// Diagnostic Settings for Storage Account
resource storageDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'storage-diagnostics'
  scope: storageAccount
  properties: {
    workspaceId: logAnalytics.id
    metrics: [
      {
        category: 'Transaction'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
}

// Outputs
output batchAccountId string = batchAccount.id
output mainframeBatch object? = enableMainframeBatch ? {
  pool: batchPool.name
  identity_id: ledgerAccess!.outputs.identityId
  client_id: ledgerAccess!.outputs.clientId
  input_url: '${storageAccount.properties.primaryEndpoints.blob}ledger-input'
  control_url: '${storageAccount.properties.primaryEndpoints.blob}ledger-control'
} : null
output batchAccountName string = batchAccount.name
output batchAccountEndpoint string = batchAccount.properties.accountEndpoint
output batchPoolId string = batchPool.id
output batchPoolName string = batchPool.name
output storageAccountId string = storageAccount.id
output storageAccountName string = storageAccount.name
output storageAccountPrimaryEndpoints object = storageAccount.properties.primaryEndpoints
output keyVaultId string = enableKeyVault ? keyVault.id : ''
output keyVaultName string = enableKeyVault ? keyVault.name : ''
output containerRegistryId string = enableContainerRegistry ? containerRegistry.id : ''
output containerRegistryName string = enableContainerRegistry ? containerRegistry.name : ''
output containerRegistryLoginServer string = enableContainerRegistry ? containerRegistry.properties.loginServer : ''
output logAnalyticsWorkspaceId string = enableMonitoring ? logAnalytics.id : ''
output logAnalyticsWorkspaceName string = enableMonitoring ? logAnalytics.name : ''
output appInsightsId string = (enableAppInsights && enableMonitoring) ? appInsights.id : ''
output appInsightsInstrumentationKey string = (enableAppInsights && enableMonitoring)
  ? appInsights.properties.InstrumentationKey
  : ''
output vnetId string = enableVnet ? vnet.id : ''
output vnetName string = enableVnet ? vnet.name : ''
output batchSubnetId string = enableVnet ? vnet.properties.subnets[0].id : ''
