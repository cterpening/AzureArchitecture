@minLength(6)
@maxLength(17)
param prefix string
param location string = 'eastus2'
param modelName string = 'gpt-5.1'
param modelVersion string = '2025-11-13'
@allowed(['Standard', 'GlobalStandard'])
param modelSku string = 'Standard'
@minValue(1)
param modelCapacity int = 10

type UiRelease = {
  @minLength(36)
  @maxLength(36)
  clientId: string
  @minLength(1)
  secretUri: string
  @minLength(1)
  @maxLength(128)
  imageTag: string
}
param ui UiRelease?
param agentPrincipalId string = ''
param enableMonitoring bool = true
param tags object = {}

type CallWorkflow = {
  @minLength(1)
  @maxLength(64)
  completionDeployment: string?
  imageDigest: string?
  @minValue(1)
  embeddingCapacity: int?
}
param conversation CallWorkflow?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

module calls '../bicep/conversation.bicep' = if (conversation != null) {
  name: 'conversation-mining'
  params: {
    prefix: prefix
    location: location
    tags: labels
    imageDigest: conversation.?imageDigest ?? ''
    embeddingCapacity: conversation.?embeddingCapacity ?? 10
    completionDeployment: conversation.?completionDeployment ?? 'chat-model'
  }
  dependsOn: [
    knowledgeAvm
    model, registry, knowledge]
}

var imageTag = ui == null ? '' : (ui!.imageTag == 'latest' ? fail('Supply a release-specific UI tag.') : ui!.imageTag)
var secretUri = parseUri(ui == null ? 'https://example.invalid/' : ui!.secretUri)
// The release tooling and model/project endpoints target Azure public cloud.
#disable-next-line no-hardcoded-env-urls
var versionlessVaultSecret = secretUri.scheme == 'https' && endsWith(secretUri.host, '.vault.azure.net') && startsWith(secretUri.path, '/secrets/') && length(split(secretUri.path, '/')) == 3 && !endsWith(secretUri.path, '/')
var secretReference = ui == null ? '' : (versionlessVaultSecret ? ui!.secretUri : fail('Supply a versionless Key Vault secret URI.'))

var labels = union({
  Environment: 'dev'
  Workload: 'foundry-basic-chat'
  ManagedBy: 'Bicep'
  Owner: 'ai-platform'
  CostCenter: 'development'
  DataClassification: 'Internal'
}, tags)
var projectEndpoint = 'https://${foundry.name}.services.ai.azure.com/api/projects/${project.name}'
var acrPull = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
var foundryUser = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '53ca6127-db72-4b80-b1b0-d745d6d5456d')
var searchReader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1407120a-92aa-4202-b7e9-c0e197c71c8f')

module foundryAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'foundry-${uniqueString(deployment().name)}'
  params: {
    name: '${prefix}ai'
    location: location
    tags: labels
    sku: 'S0'
    managedIdentities: { systemAssigned: true }
    kind: 'AIServices'
    customSubDomainName: '${prefix}ai'
    allowProjectManagement: true
    disableLocalAuth: true
    publicNetworkAccess: 'Enabled'
    restrictOutboundNetworkAccess: false
    enableTelemetry: enableAvmTelemetry
  }
}

resource foundry 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = {
  name: '${prefix}ai'
}

resource project 'Microsoft.CognitiveServices/accounts/projects@2025-06-01' = {
  parent: foundry
  name: 'chat'
  location: location
  tags: labels
  identity: { type: 'SystemAssigned' }
  properties: { displayName: 'Basic grounded chat' }
  dependsOn: [foundryAvm]
}

resource model 'Microsoft.CognitiveServices/accounts/deployments@2025-06-01' = {
  parent: foundry
  name: 'chat-model'
  sku: { name: modelSku, capacity: modelCapacity }
  properties: {
    model: { format: 'OpenAI', name: modelName, version: modelVersion }
    versionUpgradeOption: 'NoAutoUpgrade'
  }
  dependsOn: [
    foundryAvm
    project]
}

resource registry 'Microsoft.ContainerRegistry/registries@2025-11-01' = {
  name: '${prefix}acr'
  location: location
  tags: labels
  sku: { name: 'Basic' }
  properties: { adminUserEnabled: false, roleAssignmentMode: 'LegacyRegistryPermissions' }
}

module knowledgeAvm 'br/public:avm/res/search/search-service:0.13.1' = {
  name: 'knowledge-${uniqueString(deployment().name)}'
  params: {
    name: '${prefix}-knowledge'
    location: location
    tags: labels
    sku: 'basic'
    replicaCount: 1
    partitionCount: 1
    disableLocalAuth: true
    publicNetworkAccess: 'Enabled'
    enableTelemetry: enableAvmTelemetry
  }
}

resource knowledge 'Microsoft.Search/searchServices@2025-05-01' existing = {
  name: '${prefix}-knowledge'
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${prefix}-ui'
  location: location
  tags: labels
}

resource projectPull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, project.id, acrPull)
  scope: registry
  properties: { roleDefinitionId: acrPull, principalId: project.identity.principalId, principalType: 'ServicePrincipal' }
}

resource uiPull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, identity.id, acrPull)
  scope: registry
  properties: { roleDefinitionId: acrPull, principalId: identity.properties.principalId, principalType: 'ServicePrincipal' }
}

resource invoke 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(project.id, identity.id, foundryUser)
  scope: project
  properties: { roleDefinitionId: foundryUser, principalId: identity.properties.principalId, principalType: 'ServicePrincipal' }
}

resource reader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(agentPrincipalId)) {
  name: guid(knowledge.id, agentPrincipalId, searchReader)
  scope: knowledge
  properties: { roleDefinitionId: searchReader, principalId: agentPrincipalId, principalType: 'ServicePrincipal' }
  dependsOn: [knowledgeAvm]
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = if (enableMonitoring) {
  name: '${prefix}-logs'
  location: location
  tags: labels
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}

resource audit 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableMonitoring) {
  name: 'audit'
  scope: foundry
  properties: { workspaceId: workspace!.id, logs: [{ category: 'Audit', enabled: true }] }
  dependsOn: [foundryAvm]
}

resource plan 'Microsoft.Web/serverfarms@2024-11-01' = if (ui != null) {
  name: '${prefix}-plan'
  location: location
  tags: labels
  kind: 'linux'
  sku: { name: 'B1', tier: 'Basic', capacity: 1 }
  properties: { reserved: true }
}

resource site 'Microsoft.Web/sites@2024-11-01' = if (ui != null) {
  name: '${prefix}-chat'
  location: location
  tags: labels
  kind: 'app,linux,container'
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identity.id}': {} } }
  properties: {
    serverFarmId: plan!.id
    httpsOnly: true
    keyVaultReferenceIdentity: identity.id
    siteConfig: {
      alwaysOn: true
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      acrUseManagedIdentityCreds: true
      acrUserManagedIdentityID: identity.properties.clientId
      linuxFxVersion: 'DOCKER|${registry.name}.azurecr.io/chat-ui:${imageTag}'
      appSettings: [
        { name: 'WEBSITES_PORT', value: '8000' }
        { name: 'FOUNDRY_PROJECT_ENDPOINT', value: projectEndpoint }
        { name: 'FOUNDRY_AGENT_NAME', value: 'grounded-chat' }
        { name: 'AZURE_CLIENT_ID', value: identity.properties.clientId }
        { name: 'ENTRA_LOGIN_SECRET', value: '@Microsoft.KeyVault(SecretUri=${secretReference})' }
      ]
    }
  }
  dependsOn: [uiPull, invoke]
}

resource ftp 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = if (ui != null) {
  parent: site
  name: 'ftp'
  properties: { allow: false }
}

resource scm 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = if (ui != null) {
  parent: site
  name: 'scm'
  properties: { allow: false }
}

resource easyAuth 'Microsoft.Web/sites/config@2024-11-01' = if (ui != null) {
  parent: site
  name: 'authsettingsV2'
  properties: {
    platform: { enabled: true }
    httpSettings: { requireHttps: true }
    globalValidation: { requireAuthentication: true, unauthenticatedClientAction: 'RedirectToLoginPage', redirectToProvider: 'azureactivedirectory' }
    identityProviders: {
      azureActiveDirectory: {
        enabled: true
        registration: {
          clientId: ui!.clientId
          clientSecretSettingName: 'ENTRA_LOGIN_SECRET'
          openIdIssuer: '${environment().authentication.loginEndpoint}${subscription().tenantId}/v2.0'
        }
        validation: { allowedAudiences: [ui!.clientId] }
      }
    }
  }
}

output projectEndpointUrl string = projectEndpoint
output registryName string = registry.name
output searchEndpoint string = 'https://${knowledgeAvm.outputs.name}.search.windows.net'
output uiPrincipalId string = identity.properties.principalId
