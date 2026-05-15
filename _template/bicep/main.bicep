targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Standard parameters — mirror the Terraform variables exactly.
// ---------------------------------------------------------------------------

@description('Project name used for resource naming (lowercase alphanumeric, max 12 chars)')
@minLength(3)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Suffix for unique resource names. Defaults to a hash of the resource group ID.')
param resourceSuffix string = uniqueString(resourceGroup().id)

@description('Log Analytics workspace data retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Additional tags merged onto every resource')
param tags object = {}

// ---------------------------------------------------------------------------
// TODO: Add architecture-specific parameters below.
// Use @allowed([...]) for constrained choices and @secure() for secrets.
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Shared locals
// ---------------------------------------------------------------------------

var commonTags = union(tags, {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: 'Platform-Team'
  CostCenter: 'Engineering'
  DataClassification: 'Internal'
})

// CAF naming abbreviations: https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var appInsightsName  = 'appi-${projectName}-${environment}-${resourceSuffix}'

// TODO: Add architecture-specific name variables here.

// ---------------------------------------------------------------------------
// Monitoring — Log Analytics + Application Insights (always required)
// ---------------------------------------------------------------------------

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

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  kind: 'web'
  tags: commonTags
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
  }
}

// ---------------------------------------------------------------------------
// TODO: Add architecture-specific resources below.
// One logical block per service. Add diagnostic settings for each resource
// that supports them (reference logAnalytics.id as the workspace target).
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output resourceGroupName string = resourceGroup().name

output logAnalyticsWorkspaceId   string = logAnalytics.id
output logAnalyticsWorkspaceName string = logAnalytics.name

output appInsightsName              string = appInsights.name
@description('Instrumentation key — treat as sensitive')
output appInsightsInstrumentationKey string = appInsights.properties.InstrumentationKey
output appInsightsConnectionString   string = appInsights.properties.ConnectionString

// TODO: Add architecture-specific outputs here.
