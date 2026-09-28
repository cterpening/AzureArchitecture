@description('Project name (max 14 chars, lowercase alphanumeric)')
@maxLength(14)
param projectName string

@description('Deployment environment')
param environment string

@description('Azure region')
param location string = 'eastus'

@description('Log Analytics retention in days')
param logRetentionDays int = 30

@description('Workload owner')
param owner string

@description('Cost center')
param costCenter string

@description('Deploying principal object ID for Grafana Admin role')
param deployingPrincipalId string

var resourceSuffix = uniqueString(resourceGroup().id, projectName)
var shortSuffix = substring(resourceSuffix, 0, 6)

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${projectName}-${shortSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource grafana 'Microsoft.Dashboard/grafana@2023-09-01' = {
  name: 'amg-${projectName}-${shortSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'Standard'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    apiKey: 'Enabled'
    deterministicOutboundIP: 'Enabled'
    publicNetworkAccess: 'Enabled'
    grafanaMajorVersion: '10'
  }
}

// NOTE: Monitoring Reader on subscription scope requires targetScope='subscription' — assign via CLI post-deploy:
// az role assignment create --assignee <grafana-msi-id> --role "Monitoring Reader" --scope /subscriptions/<sub-id>

// Grafana Admin on the Grafana resource for deploying identity
resource grafanaAdminAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(grafana.id, deployingPrincipalId, 'GrafanaAdmin')
  scope: grafana
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '22926164-76b3-42b3-bc55-97df8dab3e41')
    principalId: deployingPrincipalId
    principalType: 'User'
  }
}

output resourceGroupName string = resourceGroup().name
output grafanaEndpoint string = grafana.properties.endpoint
output grafanaId string = grafana.id
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
