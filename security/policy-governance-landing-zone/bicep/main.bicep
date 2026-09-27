targetScope = 'subscription'

@description('Project name used in resource naming')
@minLength(2)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for supporting resources')
param location string = 'eastus'

@description('Resource suffix for uniqueness')
param resourceSuffix string = uniqueString(subscription().subscriptionId)

@description('Log retention in days')
param logRetentionDays int = 30

@description('Approved Azure regions for resource deployment')
param allowedLocations array = ['eastus', 'eastus2', 'westeurope', 'northeurope']

@description('Owner tag value')
param owner string = 'Platform-Team'

@description('Cost center tag value')
param costCenter string = 'Infrastructure'

var resourceGroupName = 'rg-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource governanceRg 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: resourceGroupName
  location: location
  tags: commonTags
}

module logAnalyticsModule 'modules/log-analytics.bicep' = {
  name: 'logAnalyticsDeploy'
  scope: governanceRg
  params: {
    name: logAnalyticsName
    location: location
    retentionInDays: logRetentionDays
    tags: commonTags
  }
}

// Policy Definition — require mandatory CAF tags (subscription scope)
resource requireTagsPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'require-mandatory-caf-tags-${resourceSuffix}'
  properties: {
    displayName: 'Require mandatory CAF tags on resources'
    policyType: 'Custom'
    mode: 'Indexed'
    description: 'Denies creation of resources missing mandatory CAF tags'
    metadata: {
      category: 'Tags'
      version: '1.0.0'
    }
    policyRule: {
      if: {
        anyOf: [
          { field: 'tags[\'Environment\']', exists: 'false' }
          { field: 'tags[\'Workload\']', exists: 'false' }
          { field: 'tags[\'ManagedBy\']', exists: 'false' }
          { field: 'tags[\'Owner\']', exists: 'false' }
          { field: 'tags[\'CostCenter\']', exists: 'false' }
          { field: 'tags[\'DataClassification\']', exists: 'false' }
        ]
      }
      then: {
        effect: 'Deny'
      }
    }
  }
}

// Policy Definition — allowed locations (subscription scope)
resource allowedLocationsPolicy 'Microsoft.Authorization/policyDefinitions@2021-06-01' = {
  name: 'allowed-locations-${resourceSuffix}'
  properties: {
    displayName: 'Restrict resource deployment to approved regions'
    policyType: 'Custom'
    mode: 'Indexed'
    description: 'Denies deployment to regions not in the approved allow-list'
    metadata: {
      category: 'General'
      version: '1.0.0'
    }
    parameters: {
      allowedLocations: {
        type: 'Array'
        metadata: {
          displayName: 'Allowed Locations'
        }
        defaultValue: allowedLocations
      }
    }
    policyRule: {
      if: {
        not: {
          field: 'location'
          in: '[parameters(\'allowedLocations\')]'
        }
      }
      then: {
        effect: 'Deny'
      }
    }
  }
}

// Policy Initiative — CAF Baseline Governance (subscription scope)
resource cafBaselineInitiative 'Microsoft.Authorization/policySetDefinitions@2021-06-01' = {
  name: 'caf-baseline-governance-${resourceSuffix}'
  properties: {
    displayName: 'CAF Baseline Governance Initiative'
    policyType: 'Custom'
    description: 'Combines mandatory tag enforcement and location restriction'
    metadata: {
      category: 'Governance'
      version: '1.0.0'
    }
    policyDefinitions: [
      {
        policyDefinitionId: requireTagsPolicy.id
        policyDefinitionReferenceId: 'require-caf-tags'
      }
      {
        policyDefinitionId: allowedLocationsPolicy.id
        policyDefinitionReferenceId: 'restrict-locations'
        parameters: {
          allowedLocations: {
            value: allowedLocations
          }
        }
      }
    ]
  }
}

output policySetId string = cafBaselineInitiative.id
output requireTagsPolicyId string = requireTagsPolicy.id
output allowedLocationsPolicyId string = allowedLocationsPolicy.id
output resourceGroupName string = governanceRg.name
