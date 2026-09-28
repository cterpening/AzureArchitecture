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

resource serviceIssueAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' = {
  name: 'alert-svchealth-issue-${environment}'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert on Azure service outages affecting monitored regions'
    enabled: true
    scopes: [
      subscription().id
    ]
    condition: {
      allOf: [
        {
          field: 'category'
          equals: 'ServiceHealth'
        }
        {
          field: 'properties.incidentType'
          equals: 'Incident'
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

resource maintenanceAlert 'Microsoft.Insights/activityLogAlerts@2020-10-01' = {
  name: 'alert-svchealth-maintenance-${environment}'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert on planned maintenance events'
    enabled: true
    scopes: [
      subscription().id
    ]
    condition: {
      allOf: [
        {
          field: 'category'
          equals: 'ServiceHealth'
        }
        {
          field: 'properties.incidentType'
          equals: 'Maintenance'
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
output serviceIssueAlertId string = serviceIssueAlert.id
output maintenanceAlertId string = maintenanceAlert.id
