@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'sentinel'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Confidential'

@description('Export Sentinel health and audit events to its workspace.')
param enableMonitoring bool = true

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var logName = 'log-${workload}-${environment}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

module sentinelAvm 'br/public:avm/res/operations-management/solution:0.3.1' = {
  name: 'avm-${uniqueString(deployment().name, 'SecurityInsights(${logName})', 'sentinel')}'
  params: {
    plan: {
      name: 'SecurityInsights(${logName})'
      publisher: 'Microsoft'
      product: 'OMSGallery/SecurityInsights'
    }
    logAnalyticsWorkspaceName: logAnalytics.name
    name: 'SecurityInsights(${logName})'
    location: location
    enableTelemetry: enableAvmTelemetry
  }
}

resource sentinel 'Microsoft.OperationsManagement/solutions@2015-11-01-preview' existing = {
  name: 'SecurityInsights(${logName})'
}

resource healthSettings 'Microsoft.SecurityInsights/settings@2023-09-01-preview' existing = {
  scope: logAnalytics
  name: 'SentinelHealth'
}

resource healthDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: healthSettings
  name: 'diag-azure-sentinel'
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
      }
    ]
  }
  dependsOn: [sentinel, sentinelAvm]
}
