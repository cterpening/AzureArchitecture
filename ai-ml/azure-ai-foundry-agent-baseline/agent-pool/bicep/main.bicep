@minLength(2)
@maxLength(30)
param name string
param location string = resourceGroup().location
param clusterName string
param searchName string
param modelAccountName string
param cosmosAccountName string
param workspaceId string
param owner string
param costCenter string
param environment string

resource cluster 'Microsoft.ContainerService/managedClusters@2024-10-01' existing = { name: clusterName }
resource search 'Microsoft.Search/searchServices@2023-11-01' existing = { name: searchName }
resource model 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = { name: modelAccountName }
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = { name: cosmosAccountName }

resource factory 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${name}-factory'
  location: location
  tags: {
    Environment: environment
    Workload: 'agent-pool'
    ManagedBy: 'Bicep'
    Owner: owner
    CostCenter: costCenter
    DataClassification: 'Confidential'
  }
}
var issuer = cluster.properties.oidcIssuerProfile.?issuerURL ?? ''
var ready = cluster.properties.apiServerAccessProfile.?enablePrivateCluster == true && cluster.properties.securityProfile.?workloadIdentity.?enabled == true && cluster.properties.oidcIssuerProfile.?enabled == true && startsWith(issuer, 'https://')

resource federation 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: factory
  name: 'factory'
  properties: {
    issuer: ready ? issuer : fail('Enable private AKS, OIDC and workload identity.')
    subject: 'system:serviceaccount:agent-pool:factory'
    audiences: ['api://AzureADTokenExchange']
  }
}
resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(search.id, factory.id, 'Search Index Data Reader')
  scope: search
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1407120a-92aa-4202-b7e9-c0e197c71c8f')
    principalId: factory.properties.principalId
    principalType: 'ServicePrincipal'
  }
}
resource inference 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(model.id, factory.id, 'Cognitive Services OpenAI User')
  scope: model
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd')
    principalId: factory.properties.principalId
    principalType: 'ServicePrincipal'
  }
}
resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' = {
  parent: cosmos
  name: '${name}-pool'
  properties: { resource: { id: '${name}-pool' } }
}
resource history 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = {
  parent: database
  name: 'conversations'
  properties: {
    resource: {
      id: 'conversations'
      partitionKey: { paths: ['/conversation'], kind: 'Hash' }
      defaultTtl: 3600
    }
  }
}
resource writer 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = {
  parent: cosmos
  name: guid(history.id, factory.id, 'history')
  properties: {
    principalId: factory.properties.principalId
    roleDefinitionId: '${cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002'
    scope: '${cosmos.id}/dbs/${database.name}/colls/${history.name}'
  }
}
resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: cosmos
  name: '${name}-data'
  properties: {
    workspaceId: workspaceId
    logAnalyticsDestinationType: 'Dedicated'
    logs: [{ category: 'DataPlaneRequests', enabled: true }]
  }
}
output factoryClientId string = factory.properties.clientId
output databaseName string = database.name
