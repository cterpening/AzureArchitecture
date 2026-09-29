// Azure Monitor Workbooks
// Pattern #146 — devops/monitor-workbooks

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'workbooks'

@description('Owner tag.')
param owner string = 'platform-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

var workspaceName = 'log-${workload}-${environment}'
var workbookName = 'wb-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

var workbookContent = '{"version":"Notebook/1.0","items":[{"type":1,"content":{"json":"## Platform Health Overview\\nCentralised view of platform metrics."},"name":"title"}],"isLocked":false}'

resource workbook 'Microsoft.Insights/workbooks@2022-04-01' = {
  name: 'a6b2e3c4-d5f6-7890-abcd-ef1234567890'
  location: location
  tags: tags
  kind: 'shared'
  properties: {
    displayName: workbookName
    serializedData: workbookContent
    version: '1.0'
    sourceId: logWorkspace.id
    category: 'workbook'
  }
}

output workspaceId string = logWorkspace.id
output workbookId string = workbook.id
