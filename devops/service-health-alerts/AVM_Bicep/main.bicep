@description('Azure region for resource group.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'svchealth'

@description('Owner tag value.')
param owner string = 'ops-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Email address for Service Health alert notifications.')
param alertEmailAddress string = 'ops-team@example.com'

@description('Azure regions to monitor.')
param monitoredRegions array = [
  'eastus2'
  'westus2'
  'Global'
]

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var actionGroupName = 'ag-svchealth-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: actionGroupName
  location: 'global'
  tags: tags
  properties: {
    groupShortName: 'svchealth'
    enabled: true
    emailReceivers: [
      {
        name: 'ops-email'
        emailAddress: alertEmailAddress
        useCommonAlertSchema: true
      }
    ]
  }
}

module serviceIssueAlertAvm 'br/public:avm/res/insights/activity-log-alert:0.4.2' = {
  name: 'avm-${uniqueString(deployment().name, 'alert-svchealth-issue-${environment}', 'serviceIssueAlert')}'
  params: {
    alertDescription: 'Alert on Azure service outages affecting monitored regions'
    conditions: [
      {
        field: 'category'
        equals: 'ServiceHealth'
      }
      {
        field: 'properties.incidentType'
        equals: 'Incident'
      }
    ]
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
    name: 'alert-svchealth-issue-${environment}'
    location: 'global'
    tags: tags
    enabled: true
    scopes: [
      subscription().id
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource serviceIssueAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' existing = {
  name: 'alert-svchealth-issue-${environment}'
}

module maintenanceAlertAvm 'br/public:avm/res/insights/activity-log-alert:0.4.2' = {
  name: 'avm-${uniqueString(deployment().name, 'alert-svchealth-maintenance-${environment}', 'maintenanceAlert')}'
  params: {
    alertDescription: 'Alert on planned maintenance events'
    conditions: [
      {
        field: 'category'
        equals: 'ServiceHealth'
      }
      {
        field: 'properties.incidentType'
        equals: 'Maintenance'
      }
    ]
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
    name: 'alert-svchealth-maintenance-${environment}'
    location: 'global'
    tags: tags
    enabled: true
    scopes: [
      subscription().id
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource maintenanceAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' existing = {
  name: 'alert-svchealth-maintenance-${environment}'
}

output actionGroupId string = actionGroup.id
output serviceIssueAlertId string = serviceIssueAlert.id
output maintenanceAlertId string = maintenanceAlert.id
