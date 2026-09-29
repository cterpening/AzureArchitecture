@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'advisor'

@description('Owner tag')
param owner string = 'governance-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-GOV-001'

@description('Alert email address')
param alertEmail string = 'alerts@example.com'

var actionGroupName = 'ag-${workload}-${environment}'
var advisorAlertName = 'alert-advisor-${workload}-${environment}'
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
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: actionGroupName
  location: 'global'
  tags: tags
  properties: {
    groupShortName: 'advisor'
    enabled: true
    emailReceivers: [
      {
        name: 'advisor-email'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

resource advisorAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' = {
  name: advisorAlertName
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when Azure Advisor generates a recommendation'
    enabled: true
    scopes: [
      resourceGroup().id
    ]
    condition: {
      allOf: [
        {
          field: 'category'
          equals: 'Recommendation'
        }
      ]
    }
    actions: {
      actionGroups: [
        {
          actionGroupId: actionGroup.id
        }
      ]
    }
  }
}

output actionGroupId string = actionGroup.id
output advisorAlertId string = advisorAlert.id
output logWorkspaceId string = logWorkspace.id
