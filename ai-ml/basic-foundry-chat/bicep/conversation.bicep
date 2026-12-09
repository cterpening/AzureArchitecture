@minLength(6)
@maxLength(17)
param prefix string
param location string
param tags object
param imageDigest string
@minLength(1)
@maxLength(64)
param completionDeployment string
@minValue(1)
param embeddingCapacity int

var deployJob = !empty(imageDigest)
var digestChars = skip(imageDigest, 7)
var validDigest = startsWith(imageDigest, 'sha256:') && length(digestChars) == 64 && empty(filter(range(0, length(digestChars)), i => !contains('0123456789abcdef', substring(digestChars, i, 1))))
var digest = deployJob && !validDigest ? fail('Use a sha256 image digest with 64 lowercase hex digits.') : imageDigest

resource foundry 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = { name: '${prefix}ai' }
resource registry 'Microsoft.ContainerRegistry/registries@2025-11-01' existing = { name: '${prefix}acr' }
resource search 'Microsoft.Search/searchServices@2025-05-01' existing = { name: '${prefix}-knowledge' }
resource embeddings 'Microsoft.CognitiveServices/accounts/deployments@2025-06-01' = {
  parent: foundry
  name: 'call-embeddings'
  sku: { name: 'Standard', capacity: embeddingCapacity }
  properties: {
    model: { format: 'OpenAI', name: 'text-embedding-3-large', version: '1' }
    versionUpgradeOption: 'NoAutoUpgrade'
  }
}
resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: '${prefix}calls'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: { minimumTlsVersion: 'TLS1_2', allowBlobPublicAccess: false, allowSharedKeyAccess: false, supportsHttpsTrafficOnly: true }
}
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' existing = {
  name: 'default'
  parent: storage
}
resource recordings 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobs
  name: 'recordings'
  properties: { publicAccess: 'None' }
}
resource insights 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobs
  name: 'insights'
  properties: { publicAccess: 'None' }
}
resource worker 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${prefix}-calls'
  location: location
  tags: tags
}
resource inputReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(recordings.id, worker.id, '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
  scope: recordings
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1')
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource outputWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(insights.id, worker.id, 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  scope: insights
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource classifier 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(foundry.id, worker.id, 'a97b65f3-24c7-4388-baec-2e87135dc908')
  scope: foundry
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a97b65f3-24c7-4388-baec-2e87135dc908')
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource modelCaller 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(foundry.id, worker.id, '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd')
  scope: foundry
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd')
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource indexWriter 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(search.id, worker.id, '8ebe5a00-799e-43f5-93ac-243d3dce84a7')
  scope: search
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '8ebe5a00-799e-43f5-93ac-243d3dce84a7')
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource imageReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, worker.id, '7f951dda-4ed3-4680-a7ca-43fe172d538d')
  scope: registry
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
    principalId: worker.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

resource jobEnv 'Microsoft.App/managedEnvironments@2024-03-01' = if (deployJob) {
  name: '${prefix}-call-env'
  location: location
  tags: tags
  properties: {}
}
resource job 'Microsoft.App/jobs@2024-03-01' = if (deployJob) {
  name: '${prefix}-calls'
  location: location
  tags: tags
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${worker.id}': {} } }
  properties: {
    environmentId: jobEnv!.id
    configuration: {
      triggerType: 'Schedule'
      replicaTimeout: 3600
      replicaRetryLimit: 1
      scheduleTriggerConfig: { cronExpression: '0 2 * * *', parallelism: 1, replicaCompletionCount: 1 }
      registries: [{ server: '${registry.name}.azurecr.io', identity: worker.id }]
    }
    template: {
      containers: [{
        name: 'calls'
        image: '${registry.name}.azurecr.io/conversation-worker@${digest}'
        resources: { cpu: json('0.5'), memory: '1Gi' }
        env: [
          { name: 'CALL_COMPLETION_DEPLOYMENT', value: completionDeployment }
          { name: 'AZURE_CLIENT_ID', value: worker.properties.clientId }
          { name: 'STORAGE_ENDPOINT', value: storage.properties.primaryEndpoints.blob }
          { name: 'CONTENT_ENDPOINT', value: 'https://${foundry.name}.services.ai.azure.com' }
          { name: 'OPENAI_ENDPOINT', value: 'https://${foundry.name}.openai.azure.com/openai/v1/' }
          { name: 'SEARCH_ENDPOINT', value: 'https://${search.name}.search.windows.net' }
        ]
      }]
    }
  }
  dependsOn: [inputReader, outputWriter, classifier, modelCaller, indexWriter, imageReader, embeddings]
}
