@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Workload')
param workload string = 'arcsql'
@description('Owner')
param owner string = 'dba-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DBA-001'

var logWorkspaceName = 'log-${workload}-${environment}'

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
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
  }
}

output logWorkspaceId string = logWorkspace.id
