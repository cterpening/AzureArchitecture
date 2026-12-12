@minLength(2)
@maxLength(13)
param name string
param location string = resourceGroup().location
param environmentName string
param workspaceId string
param registryName string
param registryHost string
param modelAccountName string
param modelSubdomain string
param modelDeployment string
param cosmosAccountName string
param tenantId string = tenant().tenantId
param workflowAudience string
param stockroomAudience string
param image string
param owner string
param costCenter string
param environment string

var tags = {
  Environment: environment
  Workload: 'stock-requests'
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
}
var services = ['workflow', 'stockroom']
var containers = ['requests', 'orders']
var suffix = last(split(image, '@sha256:'))
var validDigest = length(suffix) == 64 && empty(filter(
  range(0, length(suffix)),
  i => !contains('0123456789abcdef', substring(suffix, i, 1))
))
var pilotImage = startsWith(image, '${registryHost}/') && length(split(image, '@sha256:')) == 2 && validDigest
  ? image
  : fail('Use a SHA-256 image digest from the specified registry.')
var audiences = workflowAudience != stockroomAudience
  ? [workflowAudience, stockroomAudience]
  : fail('Use distinct Entra application IDs.')
var validModelName = !empty(modelSubdomain) && empty(filter(
  range(0, length(modelSubdomain)),
  i => !contains('abcdefghijklmnopqrstuvwxyz0123456789-', substring(modelSubdomain, i, 1))
))
var modelUrl = validModelName
  ? 'https://${modelSubdomain}.openai.azure.com/openai/v1/'
  : fail('Supply the Azure OpenAI custom subdomain label.')

resource env 'Microsoft.App/managedEnvironments@2024-03-01' existing = { name: environmentName }
resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = { name: registryName }
resource model 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = { name: modelAccountName }
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = { name: cosmosAccountName }
resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-11-15' = {
  parent: cosmos
  name: '${name}-pilot'
  properties: { resource: { id: '${name}-pilot' } }
}
resource ledgers 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-11-15' = [
  for c in containers: {
    parent: db
    name: c
    properties: {
      resource: {
        id: c
        partitionKey: { paths: ['/requestId'], kind: 'Hash' }
      }
    }
  }
]
resource identities 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [
  for service in services: {
    name: '${name}-${service}'
    location: location
    tags: tags
  }
]
resource storageAccess 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = [
  for (service, i) in services: {
    parent: cosmos
    name: guid(cosmos.id, db.id, service, identities[i].id)
    properties: {
      principalId: identities[i].properties.principalId
      roleDefinitionId: '${cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002'
      scope: '${cosmos.id}/dbs/${db.name}/colls/${containers[i]}'
    }
    dependsOn: [ledgers[i]]
  }
]
resource pull 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (service, i) in services: {
    scope: registry
    name: guid(registry.id, identities[i].id, 'AcrPull')
    properties: {
      roleDefinitionId: subscriptionResourceId(
        'Microsoft.Authorization/roleDefinitions',
        '7f951dda-4ed3-4680-a7ca-43fe172d538d'
      )
      principalId: identities[i].properties.principalId
      principalType: 'ServicePrincipal'
    }
  }
]
resource inference 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: model
  name: guid(model.id, identities[0].id, 'OpenAI User')
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd'
    )
    principalId: identities[0].properties.principalId
    principalType: 'ServicePrincipal'
  }
}
resource apps 'Microsoft.App/containerApps@2024-03-01' = [
  for (service, i) in services: {
    name: '${name}-${service}'
    location: location
    tags: tags
    identity: {
      type: 'UserAssigned'
      userAssignedIdentities: { '${identities[i].id}': {} }
    }
    properties: {
      managedEnvironmentId: env.id
      configuration: {
        activeRevisionsMode: 'Single'
        ingress: {
          external: false
          targetPort: 8080
          allowInsecure: false
          traffic: [{ latestRevision: true, weight: 100 }]
        }
        registries: [{ server: registryHost, identity: identities[i].id }]
      }
      template: {
        scale: { minReplicas: 1, maxReplicas: 3 }
        containers: [
          {
            name: service
            image: pilotImage
            resources: { cpu: json('0.5'), memory: '1Gi' }
            probes: [
              {
                type: 'Readiness'
                httpGet: { path: '/health', port: 8080 }
              }
            ]
            env: concat(
              [
                { name: 'SERVICE', value: service }
                { name: 'AZURE_CLIENT_ID', value: identities[i].properties.clientId }
                { name: 'COSMOS_ENDPOINT', value: 'https://${cosmosAccountName}.documents.azure.com:443/' }
                { name: 'COSMOS_DATABASE', value: db.name }
                { name: 'COSMOS_CONTAINER', value: containers[i] }
                { name: 'TENANT_ID', value: tenantId }
                { name: 'AUDIENCE', value: audiences[i] }
              ],
              i == 0
                ? [
                    { name: 'MODEL_BASE_URL', value: modelUrl }
                    { name: 'MODEL_DEPLOYMENT', value: modelDeployment }
                    {
                      name: 'STOCKROOM_URL'
                      value: 'https://${name}-stockroom.internal.${env.properties.defaultDomain}'
                    }
                    { name: 'STOCKROOM_SCOPE', value: 'api://${stockroomAudience}/.default' }
                  ]
                : [
                    { name: 'COORDINATOR_PRINCIPAL_ID', value: identities[0].properties.principalId }
                  ]
            )
          }
        ]
      }
    }
    dependsOn: [pull[i], storageAccess[i], inference]
  }
]
resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: cosmos
  name: '${name}-request-log'
  properties: {
    workspaceId: workspaceId
    logAnalyticsDestinationType: 'Dedicated'
    logs: [{ category: 'DataPlaneRequests', enabled: true }]
  }
}

output workflowApp string = apps[0].name
output coordinatorPrincipal string = identities[0].properties.principalId
