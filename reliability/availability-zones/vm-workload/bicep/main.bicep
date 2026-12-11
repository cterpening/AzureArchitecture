type workloadProfile = {
  name: string
  workloadSubscription: string
  location: string
  zones: string[]
  network: { spoke: string, ingress: string, front: string, api: string, gatewayIp: string, backendIp: string, clientPrefix: string }
  publicHost: string
  frontHost: string
  apiHost: string
  gatewaySecretUri: string
  frontSecretUri: string
  apiSecretUri: string
  trustedRootBase64: string
  adminSshKey: string
  vmSize: string
  frontImage: string
  apiImage: string
  tlsVaultId: string
}
type platformProfile = {
  hubId: string
  firewallIp: string
  @minLength(1)
  dnsServers: string[]
  sharedWorkspaceId: string
  policyAssignmentId: string
}

param profile workloadProfile
param platform platformProfile?
param tags object = {}

var commonTags = union({ Environment: 'dev', Workload: 'tiered-vm', ManagedBy: 'Bicep', Owner: 'application-team', CostCenter: 'unassigned', DataClassification: 'Internal' }, tags)
var secrets = { gateway: profile.gatewaySecretUri, front: profile.frontSecretUri, api: profile.apiSecretUri }
// Keep the resource indexes used for guest and gateway identity bindings explicit.
var identities = [
  { key: 'api', value: secrets.api }
  { key: 'front', value: secrets.front }
  { key: 'gateway', value: secrets.gateway }
]
var vaultParts = split(profile.tlsVaultId, '/')
var zoneSet = union(profile.zones, profile.zones)
var validZones = length(zoneSet) == length(profile.zones) && length(zoneSet) >= 2 && empty(filter(zoneSet, z => !contains(['1','2','3'],z)))
// Public Azure Key Vault supplies the exportable certificates for this workload.
#disable-next-line no-hardcoded-env-urls
var validSecrets = empty(filter(identities, kv => !startsWith(toLower(kv.value), 'https://${toLower(last(vaultParts))}.vault.azure.net/secrets/') || length(split(kv.value,'/')) != 5 || empty(last(split(kv.value,'/')))))
var validated = subscription().subscriptionId == profile.workloadSubscription && validZones && validSecrets && (platform == null || (contains(toLower(platform!.hubId), '/providers/microsoft.network/virtualnetworks/') && contains(toLower(platform!.policyAssignmentId), '/providers/microsoft.authorization/policyassignments/')))
var guestTemplate = loadTextContent('../guest/cloud-init.yaml')
var imageIds = [profile.frontImage, profile.apiImage]
var imagePathsValid = empty(filter(imageIds, id => !contains(toLower(id), '/providers/microsoft.compute/galleries/') || !contains(toLower(id), '/images/') || !contains(toLower(id), '/versions/')))
var versions = map(imageIds, id => split(last(split(id, '/')), '.'))
var threeParts = empty(filter(versions, parts => length(parts) != 3))
func isDecimal(part string) bool => !empty(part) && empty(filter(range(0, length(part)), i => !contains('0123456789', substring(part, i, 1))))
var validImages = imagePathsValid && threeParts && empty(filter(flatten(versions), part => !isDecimal(part)))
var clientSettings = {
  upstream_ip: profile.network.backendIp
  upstream_host: profile.apiHost
  trusted_root: profile.trustedRootBase64
}
var apiSettings = union(clientSettings, {tier:'api', secret_uri:secrets.api, client_id:tier[0].properties.clientId})
var frontSettings = union(clientSettings, {tier:'front', secret_uri:secrets.front, client_id:tier[1].properties.clientId})


resource tier 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = [for kv in identities: {
  name: '${profile.name}-${kv.key}-tls'
  location: profile.location
  tags: commonTags
}]

module grants 'grant.bicep' = [for (kv,i) in identities: {
  name: 'grant-${profile.name}-${kv.key}'
  scope: resourceGroup(vaultParts[2],vaultParts[4])
  params: {
    vaultName: last(vaultParts)
    secretName: last(split(kv.value, '/'))
    identityId: tier[i].id
    principalId: tier[i].properties.principalId
  }
}]

resource logs 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (platform == null) {
  name: '${profile.name}-logs'
  location: profile.location
  tags: commonTags
  properties: { sku: {name:'PerGB2018'}, retentionInDays: 30 }
}

module workload '../tiers.json' = {
  name: validated && validImages ? '${profile.name}-tiers' : fail('Invalid workload subscription, zones, certificate vault or platform binding.')
  params: {
    profile: profile
    platform: platform ?? {}
    identityIds: { api: tier[0].id, front: tier[1].id, gateway: tier[2].id }
    guestConfigs: {
      api: base64(replace(guestTemplate,'__CONFIG__',base64(string(apiSettings))))
      front: base64(replace(guestTemplate,'__CONFIG__',base64(string(frontSettings))))
    }
    tags: commonTags
  }
  dependsOn: [grants]
}
resource gateway 'Microsoft.Network/applicationGateways@2023-11-01' existing = {
  name: '${profile.name}-gateway'
}
resource diagnostic 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'workload-gateway'
  scope: gateway
  properties: {
    workspaceId: platform == null ? logs!.id : platform!.sharedWorkspaceId
    logs: [
      { category: 'ApplicationGatewayAccessLog', enabled: true }
      { category: 'ApplicationGatewayFirewallLog', enabled: true }
    ]
  }
  dependsOn: [workload]
}
