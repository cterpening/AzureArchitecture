@description('Deploy to the workload resource group containing the private Foundry account, App Service plan, registry and RBAC-enabled Key Vault.')
param settings {
  site: string
  plan: string
  account: string
  project: string
  agent_name: string
  agent_version: string
  application: string
  app_client_id: string
  registry: string
  image_digest: string
  vault: string
  login_secret: string
  workspace_id: string
  integration_subnet_id: string
  endpoint_subnet_id: string
  dns_zone_ids: { sites: string, services: string, cognitive: string, openai: string }
}
param location string = resourceGroup().location
@description('Set false when the spoke already resolves and reaches an approved Foundry private endpoint.')
param createFoundryEndpoint bool = true
var tags = { Environment: 'prod', Workload: 'foundry-landing-zone-chat', ManagedBy: 'Bicep', Owner: 'workload-team', CostCenter: 'ai-platform', DataClassification: 'Internal' }
var expectedZones = { sites: 'privatelink.azurewebsites.net', services: 'privatelink.services.ai.azure.com', cognitive: 'privatelink.cognitiveservices.azure.com', openai: 'privatelink.openai.azure.com' }
var zonesValid = reduce(items(expectedZones), true, (ok, entry) => ok && endsWith(toLower(settings.dns_zone_ids[entry.key]), '/privatednszones/${entry.value}'))
var digestOk = startsWith(settings.image_digest, 'sha256:') && length(settings.image_digest) == 71 && reduce(range(7, 64), true, (ok, i) => ok && contains('0123456789abcdef', substring(settings.image_digest, i, 1)))
var endpoint = 'https://${settings.account}.services.ai.azure.com/api/projects/${settings.project}/applications/${settings.application}/protocols/openai'
resource account 'Microsoft.CognitiveServices/accounts@2025-12-01' existing = { name: settings.account }
resource project 'Microsoft.CognitiveServices/accounts/projects@2025-12-01' existing = { parent: account, name: settings.project }
resource plan 'Microsoft.Web/serverfarms@2024-11-01' existing = { name: settings.plan }
resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = { name: settings.registry }
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: settings.vault }
resource secret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' existing = { parent: vault, name: settings.login_secret }

resource application 'Microsoft.CognitiveServices/accounts/projects/applications@2025-12-01' = {
  name: settings.application
  parent: project
  properties: {
    displayName: account.kind == 'AIServices' && account.properties.publicNetworkAccess == 'Disabled' && account.properties.disableLocalAuth == true
      ? settings.application : fail('Use a private Foundry AIServices account with local authentication disabled.')
    agents: [{ agentName: settings.agent_name }]
    authorizationPolicy: { type: 'Default' }
  }
}
resource version 'Microsoft.CognitiveServices/accounts/projects/applications/agentDeployments@2025-12-01' = {
  name: 'production'
  parent: application
  properties: {
    displayName: 'Production'
    deploymentType: 'Managed'
    protocols: [{ protocol: 'Responses', version: '1.0' }]
    agents: [{
      agentName: settings.agent_name
      agentVersion: !empty(settings.agent_version) && first(settings.agent_version) != '0' && reduce(range(0, length(settings.agent_version)), true, (ok, i) => ok && contains('0123456789', substring(settings.agent_version, i, 1))) ? settings.agent_version : fail('Pin the numbered prompt-agent version.')
    }]
  }
}
resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = { name: '${settings.site}-identity', location: location, tags: tags }
var roles = {
  invoke: '53ca6127-db72-4b80-b1b0-d745d6d5456d'
  pull: '7f951dda-4ed3-4680-a7ca-43fe172d538d'
  login: '4633458b-17de-408a-b874-0445c86b69e6'
}
resource invoke 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: application
  name: guid(application.id, identity.id, roles.invoke)
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.invoke), principalType: 'ServicePrincipal', principalId: identity.properties.principalId }
}
resource pull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: registry
  name: guid(registry.id, identity.id, roles.pull)
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.pull), principalType: 'ServicePrincipal', principalId: identity.properties.principalId }
}
resource login 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: secret
  name: guid(secret.id, identity.id, roles.login)
  properties: { roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.login), principalType: 'ServicePrincipal', principalId: identity.properties.principalId }
}

resource web 'Microsoft.Web/sites@2024-11-01' = {
  name: settings.site
  location: location
  tags: tags
  kind: 'app,linux,container'
  identity: { type: 'UserAssigned', userAssignedIdentities: { '${identity.id}': {} } }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    publicNetworkAccess: 'Disabled'
    virtualNetworkSubnetId: toLower(settings.integration_subnet_id) != toLower(settings.endpoint_subnet_id) ? settings.integration_subnet_id : fail('Separate integration and private endpoint subnets.')
    outboundVnetRouting: { applicationTraffic: true, imagePullTraffic: true }
    keyVaultReferenceIdentity: identity.id
    siteConfig: {
      alwaysOn: true
      minTlsVersion: '1.2'
      ftpsState: 'Disabled'
      vnetRouteAllEnabled: true
      acrUseManagedIdentityCreds: true
      acrUserManagedIdentityID: identity.properties.clientId
      linuxFxVersion: digestOk ? 'DOCKER|${registry.properties.loginServer}/landing-chat@${settings.image_digest}' : fail('Pin the chat image to a SHA-256 digest.')
      appSettings: [
        { name: 'AZURE_CLIENT_ID', value: identity.properties.clientId }
        { name: 'FOUNDRY_APPLICATION', value: endpoint }
        { name: 'WEBSITES_PORT', value: '8000' }
        { name: 'ENTRA_LOGIN_SECRET', value: '@Microsoft.KeyVault(SecretUri=${vault.properties.vaultUri}secrets/${settings.login_secret})' }
      ]
    }
  }
  dependsOn: [invoke, pull, login, version]
}
resource ftp 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = {
  parent: web
  name: 'ftp'
  properties: { allow: false }
}
resource scm 'Microsoft.Web/sites/basicPublishingCredentialsPolicies@2024-11-01' = {
  parent: web
  name: 'scm'
  properties: { allow: false }
}
resource auth 'Microsoft.Web/sites/config@2024-11-01' = {
  name: 'authsettingsV2'
  parent: web
  properties: {
    platform: { enabled: true }
    globalValidation: { requireAuthentication: true, unauthenticatedClientAction: 'RedirectToLoginPage', redirectToProvider: 'azureactivedirectory' }
    httpSettings: { requireHttps: true }
    identityProviders: {
      azureActiveDirectory: {
        enabled: true
        registration: { clientId: settings.app_client_id, clientSecretSettingName: 'ENTRA_LOGIN_SECRET', openIdIssuer: '${environment().authentication.loginEndpoint}${tenant().tenantId}/v2.0' }
        validation: { allowedAudiences: [settings.app_client_id] }
      }
    }
  }
}

var targets = concat([
  { group: 'sites', id: web.id, zones: [settings.dns_zone_ids.sites] }
], createFoundryEndpoint ? [
  { group: 'account', id: account.id, zones: [settings.dns_zone_ids.services, settings.dns_zone_ids.cognitive, settings.dns_zone_ids.openai] }
] : [])
resource connections 'Microsoft.Network/privateEndpoints@2024-05-01' = [for target in targets: {
  name: '${settings.site}-${target.group}-pe'
  location: location
  tags: tags
  properties: {
    subnet: { id: settings.endpoint_subnet_id }
    privateLinkServiceConnections: [{ name: target.group, properties: { privateLinkServiceId: target.id, groupIds: [target.group] } }]
  }
}]
resource zoneGroups 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = [for (target, i) in targets: {
  parent: connections[i]
  name: 'platform'
  properties: {
    privateDnsZoneConfigs: map(target.zones, id => { name: last(split(id, '/')), properties: { privateDnsZoneId: zonesValid ? id : fail('Supply the central Azure private DNS zones.') } })
  }
}]
resource logs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'chat-workload'
  scope: web
  properties: { workspaceId: settings.workspace_id, logs: [for category in ['AppServiceHTTPLogs', 'AppServiceConsoleLogs']: { category: category, enabled: true }] }
}
output applicationScope string = application.id
output chatIdentity string = identity.properties.principalId
