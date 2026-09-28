targetScope = 'subscription'

@description('Project name for resource naming (max 14 lowercase alphanumeric)')
@minLength(2)
@maxLength(14)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for Log Analytics resource group')
param location string = 'eastus'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(subscription().id)

@description('Log retention in days')
param logRetentionDays int = 90

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Engineering'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}

var rgName = 'rg-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'

resource rg 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: rgName
  location: location
  tags: commonTags
}

module logAnalyticsModule 'modules/loganalytics.bicep' = {
  name: 'logAnalyticsDeployment'
  scope: rg
  params: {
    name: logAnalyticsName
    location: location
    tags: commonTags
    retentionInDays: logRetentionDays
  }
}

// Azure Policy — Require Environment tag on resources
resource requireEnvTagPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'require-environment-tag-${resourceSuffix}'
  properties: {
    policyType: 'Custom'
    mode: 'All'
    displayName: 'Require Environment tag on resources'
    description: 'Enforces the presence of an Environment tag on all resources'
    metadata: {
      category: 'Tags'
      version: '1.0.0'
    }
    policyRule: {
      if: {
        field: 'tags[\'Environment\']'
        exists: 'false'
      }
      then: {
        effect: 'Deny'
      }
    }
  }
}

resource requireEnvTagAssignment 'Microsoft.Authorization/policyAssignments@2022-06-01' = {
  name: 'require-env-tag-${resourceSuffix}'
  properties: {
    policyDefinitionId: requireEnvTagPolicy.id
    description: 'Deny resources without Environment tag'
    displayName: 'Require Environment tag'
  }
}

output resourceGroupName string = rg.name
output logAnalyticsWorkspaceId string = logAnalyticsModule.outputs.workspaceId
output policyDefinitionId string = requireEnvTagPolicy.id
