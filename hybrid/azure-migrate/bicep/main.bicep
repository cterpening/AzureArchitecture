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

output migrateProjectId string = migrateProject.id
output logWorkspaceId string = logWorkspace.id
output storageAccountId string = storageAccount.id
