// Azure Storage Lifecycle Management
// Pattern #154 — storage/storage-lifecycle-mgmt

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'stlifecycle'

@description('Owner tag.')
param owner string = 'data-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@sealed()
type MainframeArchive = {
  @minLength(3)
  @maxLength(24)
  accountName: string
  @minLength(36)
  @maxLength(36)
  principalId: string
}
param mainframeArchive MainframeArchive?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var storageName = toLower(take(replace('st${workload}${environment}', '-', ''), 24))

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: tags
  sku: {
    name: 'Standard_GRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storage
  name: 'default'
  properties: {
    isVersioningEnabled: true
    changeFeed: {
      enabled: true
    }
    deleteRetentionPolicy: {
      enabled: true
      days: 30
    }
  }
}

module lifecyclePolicyAvm 'br/public:avm/res/storage/storage-account/management-policy:0.1.0' = {
  name: 'avm-${uniqueString(deployment().name, 'default', 'lifecyclePolicy')}'
  params: {
    storageAccountName: storage.name
    rules: [
      {
        name: 'tier-to-cool'
        enabled: true
        type: 'Lifecycle'
        definition: {
          filters: {
            blobTypes: ['blockBlob']
          }
          actions: {
            baseBlob: {
              tierToCool: {
                daysAfterModificationGreaterThan: 30
              }
              tierToArchive: {
                daysAfterModificationGreaterThan: 90
              }
              delete: {
                daysAfterModificationGreaterThan: 365
              }
            }
            snapshot: {
              delete: {
                daysAfterCreationGreaterThan: 30
              }
            }
            version: {
              delete: {
                daysAfterCreationGreaterThan: 90
              }
            }
          }
        }
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    storage
  ]
}

output storageAccountName string = storage.name

module mainframe '../bicep/./mainframe.bicep' = if (mainframeArchive != null) {
  name: 'mainframe-archive'
  params: {
    accountName: mainframeArchive!.accountName
    principalId: mainframeArchive!.principalId
    location: location
    tags: tags
    lifecycleAccountName: storage.name
  }
}
