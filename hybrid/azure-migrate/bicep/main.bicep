import { oracleProfile } from './oracle-target.bicep'

@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'migrate'

@description('Owner tag')
param owner string = 'migration-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-MIG-001'

@description('Additional tags to retain on the migration project')
param additionalProjectTags object = {}

@description('Export read, write and delete operations on the utility Blob service to Log Analytics.')
param enableUtilityBlobLogs bool = false

@description('Optional private Oracle standby target and network connection to the migration hub.')
param oracleTarget oracleProfile?

module oracleLanding 'oracle-target.bicep' = if (oracleTarget != null) {
  name: 'oracle-standby-target'
  params: {
    target: oracleTarget!
    location: location
    tags: tags
  }
}

type exadataProfile = {
  name: string
  cloudExadataInfrastructureId: string
  @minValue(1)
  cpuCoreCount: int
  displayName: string
  giVersion: string
  @maxLength(23)
  hostname: string
  @minLength(1)
  sshPublicKeys: string[]
  subnetId: string
  vnetId: string
  @minLength(1)
  dbServers: string[]
  licenseModel: 'LicenseIncluded' | 'BringYourOwnLicense'
  dataStoragePercentage: 35 | 40 | 60 | 80
  isLocalBackupEnabled: bool
}

@description('Optional VM cluster on an existing entitled Exadata infrastructure. Select the license model explicitly.')
param exadataTarget exadataProfile?

module exadataLanding '../oracle/exadata.json' = if (exadataTarget != null) {
  name: 'oracle-exadata-target'
  params: {
    location: location
    tags: tags
    cluster: startsWith(toLower(exadataTarget!.subnetId), '${toLower(exadataTarget!.vnetId)}/subnets/') && length(union(exadataTarget!.dbServers, exadataTarget!.dbServers)) == length(exadataTarget!.dbServers) ? exadataTarget! : fail('Choose distinct DB servers and a client subnet in the specified VNet.')
  }
}

var migrateProjectName = 'migproject-${workload}-${environment}'
var logWorkspaceName = 'log-${workload}-${environment}'
var storageAccountName = 'stmig${environment}${take(uniqueString(workload), 6)}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logWorkspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
  }
}

resource migrateProject 'Microsoft.Migrate/migrateProjects@2023-01-01' = {
  name: migrateProjectName
  location: location
  properties: {
    utilityStorageAccountId: storageAccount.id
    publicNetworkAccess: 'Enabled'
  }
}

resource projectTags 'Microsoft.Resources/tags@2021-04-01' = {
  name: 'default'
  scope: migrateProject
  properties: {
    tags: union(additionalProjectTags, tags)
  }
}

resource utilityBlobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = {
  parent: storageAccount
  name: 'default'
}

resource utilityLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableUtilityBlobLogs) {
  name: 'diag-migrate-utility-blob'
  scope: utilityBlobs
  properties: {
    workspaceId: logWorkspace.id
    logs: [for category in ['StorageRead', 'StorageWrite', 'StorageDelete']: {
      category: category
      enabled: true
    }]
  }
}

output migrateProjectId string = migrateProject.id
output logWorkspaceId string = logWorkspace.id
output storageAccountId string = storageAccount.id
