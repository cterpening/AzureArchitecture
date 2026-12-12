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

@description('Approved Windows connected machine. Omit extension to preserve agent settings. See management/README.md.')
param arcSqlHost object = {}
resource arcMachine 'Microsoft.HybridCompute/machines@2024-07-10' existing = if (!empty(arcSqlHost)) {
  name: arcSqlHost.machineName
  scope: resourceGroup(arcSqlHost.resourceGroupName)
}
module management 'sql-management.bicep' = if (!empty(arcSqlHost)) {
  name: 'arc-sql-management'
  scope: resourceGroup(arcSqlHost.resourceGroupName)
  params: { host: arcSqlHost, machineLocation: arcMachine!.location, osType: arcMachine!.properties.osType! }
}
resource queryAudit 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(arcSqlHost.?queryAuditWorkspaceId ?? '')) {
  scope: logWorkspace
  name: 'sql-management-query-audit'
  properties: {
    workspaceId: arcSqlHost.queryAuditWorkspaceId
    logs: [{ category: 'Audit', enabled: true }]
  }
}
output logWorkspaceId string = logWorkspace.id
