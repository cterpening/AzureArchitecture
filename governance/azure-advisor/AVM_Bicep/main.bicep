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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

module advisorAlertAvm 'br/public:avm/res/insights/activity-log-alert:0.4.2' = {
  name: 'avm-${uniqueString(deployment().name, advisorAlertName, 'advisorAlert')}'
  params: {
    alertDescription: 'Alert when Azure Advisor generates a recommendation'
    conditions: [
      {
        field: 'category'
        equals: 'Recommendation'
      }
    ]
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
    name: advisorAlertName
    location: 'global'
    tags: tags
    enabled: true
    scopes: [
      resourceGroup().id
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource advisorAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' existing = {
  name: advisorAlertName
}

output actionGroupId string = actionGroup.id
output advisorAlertId string = advisorAlert.id
output logWorkspaceId string = logWorkspace.id
