@description('Project name used in resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log retention in days')
param logRetentionDays int = 30

@description('DNS prefix for fleet hub')
param hubDnsPrefix string = 'hub-fleet'

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Export platform metrics only when this fleet advertises AllMetrics in its diagnostic categories.')
param exportFleetMetrics bool = false

var fleetName = 'fleet-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource fleetManager 'Microsoft.ContainerService/fleets@2024-04-01' = {
  name: fleetName
  location: location
  tags: commonTags
  properties: {
    hubProfile: {
      dnsPrefix: hubDnsPrefix
    }
  }
}

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${fleetName}'
  scope: fleetManager
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'kube-audit'
        enabled: true
      }
      {
        category: 'kube-controller-manager'
        enabled: true
      }
    ]
    metrics: exportFleetMetrics ? [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ] : []
  }
}

output fleetManagerId string = fleetManager.id
output fleetManagerName string = fleetManager.name
output logAnalyticsWorkspaceId string = logAnalytics.id
