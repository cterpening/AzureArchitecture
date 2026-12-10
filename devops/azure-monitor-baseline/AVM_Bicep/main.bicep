// =============================================================================
// Azure Monitor Baseline — Pattern #110
// Log Analytics, Application Insights, Action Group, CPU alert, log alert
// =============================================================================

@description('Project name used as a base for resource naming.')
param projectName string

@description('Deployment environment (e.g. dev, staging, prod).')
param environment string

@description('Azure region for all resources.')
param location string = resourceGroup().location

@description('Short suffix appended to resource names for uniqueness.')
param resourceSuffix string

@description('Email address for alert notifications.')
param alertEmail string = 'ops@example.com'

@description('Number of HTTP 5xx errors per evaluation window that triggers the log alert.')
param errorThreshold int = 10

@description('Log Analytics workspace retention in days.')
param logRetentionDays int = 90

@description('Workload owner tag value.')
param owner string

@description('Cost centre tag value.')
param costCenter string

type arcTarget = {
  @minLength(1)
  name: string
  @minLength(1)
  resourceGroupName: string
}

@description('Existing Arc-enabled machine in this subscription. Omit to leave Arc performance collection off.')
param arcHost arcTarget?

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var baseName = '${projectName}-${environment}-${resourceSuffix}'
var tags = {
  Project: projectName
  Environment: environment
  Owner: owner
  CostCenter: costCenter
  ManagedBy: 'Bicep'
  Pattern: 'azure-monitor-baseline'
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${baseName}'
  location: location
  tags: tags
  properties: {
    retentionInDays: logRetentionDays
    sku: {
      name: 'PerGB2018'
    }
  }
}

// ---------------------------------------------------------------------------
// Application Insights (workspace-based)
// ---------------------------------------------------------------------------

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-${baseName}'
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspace.id
    RetentionInDays: logRetentionDays
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
}

// ---------------------------------------------------------------------------
// Action Group (email receiver)
// ---------------------------------------------------------------------------

module actionGroupAvm 'br/public:avm/res/insights/action-group:0.8.0' = {
  name: 'avm-${uniqueString(deployment().name, 'ag-${baseName}', 'actionGroup')}'
  params: {
    name: 'ag-${baseName}'
    location: 'global'
    tags: tags
    groupShortName: 'ops-alerts'
    enabled: true
    emailReceivers: [
      {
        name: 'ops-email'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' existing = {
  name: 'ag-${baseName}'
}

// ---------------------------------------------------------------------------
// CPU Metric Alert (> 80% average over 5 min)
// ---------------------------------------------------------------------------

resource cpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-cpu-${baseName}'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when average CPU percentage exceeds 80% over 5 minutes'
    severity: 2
    enabled: true
    scopes: [
      resourceGroup().id
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    targetResourceType: 'Microsoft.Compute/virtualMachines'
    targetResourceRegion: location
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'cpu-condition'
          criterionType: 'StaticThresholdCriterion'
          metricName: 'Percentage CPU'
          metricNamespace: 'Microsoft.Compute/virtualMachines'
          operator: 'GreaterThan'
          threshold: 80
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
  dependsOn: [
    actionGroupAvm
  ]
}

// ---------------------------------------------------------------------------
// Scheduled Query Rule — HTTP 5xx Log Alert
// ---------------------------------------------------------------------------

resource logAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = {
  name: 'alert-http5xx-${baseName}'
  location: location
  tags: tags
  properties: {
    description: 'Alert when HTTP 5xx error count exceeds threshold in 5-minute window'
    severity: 2
    enabled: true
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    scopes: [
      logAnalyticsWorkspace.id
    ]
    criteria: {
      allOf: [
        {
          query: 'AppRequests | where toint(ResultCode) >= 500'
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: errorThreshold
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    actions: {
      actionGroups: [
        actionGroup.id
      ]
    }
  }
  dependsOn: [
    actionGroupAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

resource arcMachine 'Microsoft.HybridCompute/machines@2024-07-10' existing = if (arcHost != null) {
  name: arcHost.?name ?? 'unused'
  scope: resourceGroup(arcHost.?resourceGroupName ?? resourceGroup().name)
}

module arcPerformance '../bicep/arc-performance.bicep' = if (arcHost != null) {
  name: 'arc-perf-${uniqueString(resourceGroup().id, baseName)}'
  scope: resourceGroup(arcHost.?resourceGroupName ?? resourceGroup().name)
  params: {
    machineName: arcHost.?name ?? 'unused'
    machineLocation: arcHost != null ? arcMachine!.location : ''
    osType: arcHost != null ? arcMachine!.properties.osType! : ''
    baseName: baseName
    workspaceId: logAnalyticsWorkspace.id
    workspaceLocation: location
    tags: tags
  }
}

output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
output appInsightsInstrumentationKey string = appInsights.properties.InstrumentationKey
output appInsightsConnectionString string = appInsights.properties.ConnectionString
output actionGroupId string = actionGroup.id
