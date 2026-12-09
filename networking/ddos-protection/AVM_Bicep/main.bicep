@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region')
param location string = resourceGroup().location

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('VNet address space')
param vnetCidr string = '10.0.0.0/16'

@description('Web subnet CIDR')
param webSubnetCidr string = '10.0.1.0/24'

@description('App subnet CIDR')
param appSubnetCidr string = '10.0.2.0/24'

@description('Alert email address')
param alertEmail string = 'ops-team@example.com'

@description('Log retention in days')
param logRetentionDays int = 30

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var ddosPlanName = 'ddos-${projectName}-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: logRetentionDays
  }
}

module ddosPlanAvm 'br/public:avm/res/network/ddos-protection-plan:0.3.2' = {
  name: 'avm-${uniqueString(deployment().name, ddosPlanName, 'ddosPlan')}'
  params: {
    name: ddosPlanName
    location: location
    tags: commonTags
    enableTelemetry: enableAvmTelemetry
  }
}

resource ddosPlan 'Microsoft.Network/ddosProtectionPlans@2023-04-01' existing = {
  name: ddosPlanName
}

resource protectedVnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: { addressPrefixes: [vnetCidr] }
    enableDdosProtection: true
    ddosProtectionPlan: { id: ddosPlan.id }
    subnets: [
      {
        name: 'snet-web'
        properties: { addressPrefix: webSubnetCidr }
      }
      {
        name: 'snet-app'
        properties: { addressPrefix: appSubnetCidr }
      }
    ]
  }
  dependsOn: [
    ddosPlanAvm
  ]
}

resource webPip 'Microsoft.Network/publicIPAddresses@2023-04-01' = {
  name: 'pip-web-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: 'ag-ddos-${projectName}-${resourceSuffix}'
  location: 'global'
  tags: commonTags
  properties: {
    groupShortName: 'ddosalerter'
    enabled: true
    emailReceivers: [
      {
        name: 'ops-team'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

resource ddosAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-ddos-${projectName}-${resourceSuffix}'
  location: 'global'
  tags: commonTags
  properties: {
    description: 'DDoS attack detected on protected public IP'
    severity: 1
    enabled: true
    scopes: [webPip.id]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'DDoSAttack'
          metricNamespace: 'Microsoft.Network/publicIPAddresses'
          metricName: 'IfUnderDDoSAttack'
          operator: 'GreaterThan'
          threshold: 0
          timeAggregation: 'Maximum'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      { actionGroupId: actionGroup.id }
    ]
  }
}

resource pipDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-pip-${resourceSuffix}'
  scope: webPip
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'DDoSProtectionNotifications'
        enabled: true
      }
      {
        category: 'DDoSMitigationFlowLogs'
        enabled: true
      }
      {
        category: 'DDoSMitigationReports'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

output ddosPlanId string = ddosPlan.id
output protectedVnetId string = protectedVnet.id
output webPublicIp string = webPip.properties.ipAddress
output logAnalyticsWorkspaceId string = logAnalytics.id
