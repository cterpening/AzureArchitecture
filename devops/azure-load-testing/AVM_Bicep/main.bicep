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

@description('Object ID of the deploying principal for role assignment')
param deployingPrincipalId string

@description('Create a private container for performance-model run reports.')
param enableCapacityReports bool = false

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var resourceSuffix = substring(uniqueString(resourceGroup().id, projectName), 0, 6)

var commonTags = {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${projectName}-${resourceSuffix}'
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

module loadTestAvm 'br/public:avm/res/load-test-service/load-test:0.4.4' = {
  name: 'avm-${uniqueString(deployment().name, 'alt-${projectName}-${resourceSuffix}', 'loadTest')}'
  params: {
    name: 'alt-${projectName}-${resourceSuffix}'
    location: location
    tags: commonTags
    managedIdentities: {
      systemAssigned: true
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource loadTest 'Microsoft.LoadTestService/loadTests@2022-12-01' existing = {
  name: 'alt-${projectName}-${resourceSuffix}'
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: 'st${projectName}${resourceSuffix}'
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource testScriptsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${storageAccount.name}/default/test-scripts'
  properties: {
    publicAccess: 'None'
  }
}

resource capacityReports 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = if (enableCapacityReports) {
  name: '${storageAccount.name}/default/capacity-reports'
  properties: {
    publicAccess: 'None'
    metadata: {
      profile: loadJsonContent('../terraform/capacity-profile.json').profile
    }
  }
}

// Load Test Contributor role definition ID
var loadTestContributorRoleId = '749a398d-560b-491b-bb21-08924219302e'

resource loadTestContributorAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(loadTest.id, deployingPrincipalId, loadTestContributorRoleId)
  scope: loadTest
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', loadTestContributorRoleId)
    principalId: deployingPrincipalId
    principalType: 'User'
  }
  dependsOn: [
    loadTestAvm
  ]
}

output resourceGroupName string = resourceGroup().name
output loadTestId string = loadTest.id
output storageAccountName string = storageAccount.name
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
