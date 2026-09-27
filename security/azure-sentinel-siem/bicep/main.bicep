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

@description('Log retention in days (minimum 30 for Sentinel)')
@minValue(30)
param logRetentionDays int = 90

@description('Owner tag value')
param owner string = 'Security-Team'

@description('Cost center tag value')
param costCenter string = 'Security'

var sentinelLawName = 'law-sentinel-${projectName}-${resourceSuffix}'
var automationName = 'auto-sentinel-${projectName}-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Restricted'
}

// Dedicated Log Analytics Workspace for Sentinel
resource sentinelWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: sentinelLawName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// Onboard Microsoft Sentinel onto the workspace
resource sentinelOnboarding 'Microsoft.SecurityInsights/onboardingStates@2023-02-01' = {
  name: 'default'
  scope: sentinelWorkspace
  properties: {}
}

// Automation Account for playbook orchestration
resource automationAccount 'Microsoft.Automation/automationAccounts@2023-11-01' = {
  name: automationName
  location: location
  tags: commonTags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    sku: {
      name: 'Basic'
    }
  }
}

// Diagnostic settings for Automation Account
resource automationDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${automationName}'
  scope: automationAccount
  properties: {
    workspaceId: sentinelWorkspace.id
    logs: [
      {
        category: 'JobLogs'
        enabled: true
      }
      {
        category: 'JobStreams'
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

output sentinelWorkspaceId string = sentinelWorkspace.id
output sentinelWorkspaceName string = sentinelWorkspace.name
output automationAccountId string = automationAccount.id
output automationAccountPrincipalId string = automationAccount.identity.principalId
