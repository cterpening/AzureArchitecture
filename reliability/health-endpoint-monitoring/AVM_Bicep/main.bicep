param location string = 'eastus2'
param workload string = 'healthmon'
@allowed(['dev', 'staging', 'prod'])
param environment string = 'prod'
param owner string = 'platform-team@example.com'
param costCenter string = 'Engineering'
param dataClassification string = 'Internal'
param tags object = {}

@description('Linux App Service SKU that supports Always On and health checks.')
param appSku string = 'S1'
@description('Path starting with / served by the application with HTTP 200 when healthy.')
param healthPath string = '/health'
param enableMonitoring bool = true
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30
@minValue(0)
@maxValue(100)
param availabilityThreshold int = 99
@description('Optional real email recipient for availability alerts. Empty keeps the action group without email delivery.')
param alertEmail string = ''

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = uniqueString(resourceGroup().id, workload, environment)
var prefix = '${workload}-${environment}-${take(suffix, 8)}'
var resourceTags = union(
  {
    Workload: workload
    Environment: environment
    Owner: owner
    CostCenter: costCenter
    DataClassification: dataClassification
    ManagedBy: 'Bicep'
  },
  tags
)
var testName = 'webtest-health-${prefix}'

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: 'asp-${prefix}'
  location: location
  kind: 'linux'
  sku: { name: appSku }
  tags: resourceTags
  properties: { reserved: true }
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-${prefix}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: logRetentionDays }
}
resource insights 'Microsoft.Insights/components@2020-02-02' = if (enableMonitoring) {
  name: 'appi-${prefix}'
  location: location
  tags: resourceTags
  kind: 'web'
  properties: { Application_Type: 'web', WorkspaceResourceId: workspace!.id }
}
// For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
module appAvm 'br/public:avm/res/web/site:0.24.1' = {
  name: 'avm-${uniqueString(deployment().name, 'app-${prefix}', 'app')}'
  params: {
    serverFarmResourceId: plan.id
    kind: 'app,linux'
    clientAffinityProxyEnabled: false
    clientCertMode: 'Required'
    name: 'app-${prefix}'
    location: location
    tags: resourceTags
    managedIdentities: {
      systemAssigned: true
    }
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'NODE|24-lts'
      healthCheckPath: healthPath
      alwaysOn: true
      minTlsVersion: '1.2'
      appSettings: concat(
        [
          { name: 'WEBSITE_RUN_FROM_PACKAGE', value: '1' }
          { name: 'WEBSITE_HEALTHCHECK_MAXPINGFAILURES', value: '10' }
        ],
        enableMonitoring
          ? [
              { name: 'APPLICATIONINSIGHTS_CONNECTION_STRING', value: insights!.properties.ConnectionString }
            ]
          : []
      )
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource app 'Microsoft.Web/sites@2023-12-01' existing = {
  name: 'app-${prefix}'
}

resource webTest 'Microsoft.Insights/webtests@2022-06-15' = if (enableMonitoring) {
  name: testName
  location: location
  kind: 'standard'
  tags: union(resourceTags, { 'hidden-link:${insights!.id}': 'Resource' })
  properties: {
    Kind: 'standard'
    Name: testName
    SyntheticMonitorId: testName
    Enabled: true
    Frequency: 300
    Timeout: 30
    Locations: [
      { Id: 'us-ca-sjc-azr' }
      { Id: 'us-va-ash-azr' }
      { Id: 'emea-nl-ams-azr' }
    ]
    Request: { RequestUrl: 'https://${app.properties.defaultHostName}${healthPath}', HttpVerb: 'GET' }
    ValidationRules: { ExpectedHttpStatusCode: 200, SSLCheck: true, SSLCertRemainingLifetimeCheck: 7 }
  }
  dependsOn: [
    appAvm
  ]
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = if (enableMonitoring) {
  name: 'ag-${prefix}'
  location: 'global'
  tags: resourceTags
  properties: {
    groupShortName: 'healthalert'
    enabled: true
    emailReceivers: empty(alertEmail) ? [] : [{ name: 'ops-email', emailAddress: alertEmail }]
  }
}
resource alert 'Microsoft.Insights/metricAlerts@2018-03-01' = if (enableMonitoring) {
  name: 'alert-availability-${prefix}'
  location: 'global'
  tags: resourceTags
  properties: {
    description: 'Average endpoint availability below ${availabilityThreshold}%'
    enabled: true
    severity: 1
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    scopes: [insights!.id]
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'availability'
          metricNamespace: 'microsoft.insights/components'
          metricName: 'availabilityResults/availabilityPercentage'
          operator: 'LessThan'
          threshold: availabilityThreshold
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [{ actionGroupId: actionGroup!.id }]
  }
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  scope: app
  name: 'diag-app-service'
  properties: {
    workspaceId: workspace!.id
    logs: [{ categoryGroup: 'allLogs', enabled: true }]
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
  dependsOn: [
    appAvm
  ]
}

output appUrl string = 'https://${app.properties.defaultHostName}'
output healthUrl string = 'https://${app.properties.defaultHostName}${healthPath}'
