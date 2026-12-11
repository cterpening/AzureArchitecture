@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'storage-team@example.com'
@description('Cost center')
param costCenter string = 'CC-STG-002'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

type custodyConfig = {
  @minValue(1)
  @maxValue(146000)
  retentionDays: int
  @minLength(36)
  @maxLength(36)
  writerPrincipalId: string
  @minLength(36)
  @maxLength(36)
  readerPrincipalId: string
}

@description('Optional retention and Entra principals for the private evidence container.')
param custody custodyConfig?

var tags = {
  Environment: environment
  Workload: 'secure-storage'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

module storageAccountAvm 'br/public:avm/res/storage/storage-account:0.33.4' = {
  name: 'avm-${uniqueString(deployment().name, 'stsecure${environment}', 'storageAccount')}'
  params: {
    blobServices: {}
    requireInfrastructureEncryption: false
    allowBlobPublicAccess: false
    isLocalUserEnabled: true
    name: 'stsecure${environment}'
    location: location
    tags: tags
    kind: 'StorageV2'
    managedIdentities: {
      systemAssigned: true
    }
    skuName: 'Standard_GRS'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowSharedKeyAccess: false
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' existing = {
  name: 'stsecure${environment}'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-storage-${environment}'
  location: location
  tags: tags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

module evidenceCustody '../custody/resources.json' = if (custody != null) {
  name: 'evidence-custody'
  dependsOn: [storageAccountAvm]
  params: {
    accountName: storageAccount.name
    retentionDays: custody!.retentionDays
    writerPrincipalId: custody!.writerPrincipalId
    readerPrincipalId: toLower(custody!.writerPrincipalId) == toLower(custody!.readerPrincipalId) ? fail('Use different custodian and verifier principals.') : custody!.readerPrincipalId
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storageAccount
  name: 'default'
}

resource custodyDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (custody != null) {
  name: 'evidence-blob-access'
  scope: blobService
  properties: {
    workspaceId: logWorkspace.id
    logs: [for category in ['StorageRead', 'StorageWrite', 'StorageDelete']: {
      category: category
      enabled: true
    }]
  }
  dependsOn: [evidenceCustody]
}

output storageAccountId string = storageAccount.id
