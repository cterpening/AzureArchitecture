@minLength(4)
@maxLength(26)
param name string
param location string = 'eastus2'
param sshPublicKey string
param adminUsername string = 'azureuser'
type remoteApp = {
  tenant_id: string
  site_id: string
  hostname: string
  @minLength(1)
  @maxLength(140)
  request_message: string
}
param providerApp remoteApp?
param consumerDnsRecord string = ''
param tags object = {}
var consumer = providerApp != null
var publish = !empty(consumerDnsRecord)
var invalidRecordCharacters = filter(range(0, length(consumerDnsRecord)), i => !contains('abcdefghijklmnopqrstuvwxyz0123456789-.', substring(consumerDnsRecord, i, 1)))
var validRecord = !empty(consumerDnsRecord) && !contains(split(consumerDnsRecord, '.'), '') && empty(invalidRecordCharacters)
var remoteId = providerApp.?site_id ?? ''
var different = !consumer || (toLower(providerApp!.tenant_id) != toLower(tenant().tenantId) && toLower(split(remoteId, '/')[?2] ?? '') != toLower(subscription().subscriptionId))
var validRemote = !consumer || (startsWith(toLower(remoteId), '/subscriptions/') && length(split(remoteId, '/')) == 9 && contains(toLower(remoteId), '/providers/microsoft.web/sites/') && endsWith(providerApp!.hostname, '.azurewebsites.net'))
var endpointIp = '10.64.1.10'
var resourceTags = union({
  Environment: 'dev'
  Workload: 'cross-tenant-private-app'
  ManagedBy: 'Bicep'
  Owner: 'platform-team'
  CostCenter: 'unassigned'
  DataClassification: 'Internal'
}, tags)
var code = loadFileAsBase64('../../../front-door-waf/regional-private-origins/origin.cjs')
resource plan 'Microsoft.Web/serverfarms@2024-11-01' = if (!consumer) {
  name: 'asp-${name}'
  location: location
  tags: resourceTags
  kind: 'linux'
  sku: { name: 'P1v3' }
  properties: { reserved: true }
}
resource app 'Microsoft.Web/sites@2024-11-01' = if (!consumer) {
  name: 'app-${name}'
  location: location
  tags: resourceTags
  kind: 'app,linux'
  identity: { type: 'SystemAssigned' }
  properties: {
    serverFarmId: plan!.id
    httpsOnly: true
    publicNetworkAccess: 'Disabled'
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'NODE|24-lts'
      minTlsVersion: '1.2'
      appCommandLine: 'printf \'%s\' \'${code}\' | base64 -d > /tmp/origin.cjs && exec node /tmp/origin.cjs'
      appSettings: [{ name: 'ORIGIN_ROLE', value: 'provider' }, { name: 'DEPLOYMENT_REGION', value: location }, { name: 'ORIGIN_READY', value: 'true' }]
    }
  }
}
resource publicIp 'Microsoft.Network/publicIPAddresses@2024-05-01' = {
  name: 'egress-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}
resource nat 'Microsoft.Network/natGateways@2024-05-01' = {
  name: 'nat-${name}'
  location: location
  tags: resourceTags
  sku: { name: 'Standard' }
  properties: { publicIpAddresses: [{ id: publicIp.id }] }
}
resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'vnet-${name}'
  location: location
  tags: resourceTags
  properties: {
    addressSpace: { addressPrefixes: ['10.64.0.0/16'] }
    subnets: [
      { name: 'endpoint', properties: { addressPrefix: '10.64.1.0/24', privateEndpointNetworkPolicies: 'Disabled' } }
      { name: 'client', properties: { addressPrefix: '10.64.2.0/24', natGateway: { id: nat.id } } }
    ]
  }
}
resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: 'privatelink.azurewebsites.net'
  location: 'global'
  tags: resourceTags
}
resource link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: zone
  name: 'local'
  location: 'global'
  tags: resourceTags
  properties: { registrationEnabled: false, virtualNetwork: { id: vnet.id } }
}
var siteId = consumer ? remoteId : app!.id
var connection = { name: 'site', properties: union({ privateLinkServiceId: siteId, groupIds: ['sites'] }, consumer ? { requestMessage: providerApp!.request_message } : {}) }
resource pe 'Microsoft.Network/privateEndpoints@2024-05-01' = {
  name: different && validRemote ? 'pe-${name}' : fail('Use the provider site ID with credentials in a distinct consumer tenant and subscription.')
  location: location
  tags: resourceTags
  properties: {
    subnet: { id: '${vnet.id}/subnets/endpoint' }
    ipConfigurations: [{ name: 'site', properties: { groupId: 'sites', memberName: 'sites', privateIPAddress: endpointIp } }]
    privateLinkServiceConnections: consumer ? [] : [connection]
    manualPrivateLinkServiceConnections: consumer ? [connection] : []
  }
}
resource group 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01' = if (!consumer) {
  parent: pe
  name: 'provider-app'
  properties: { privateDnsZoneConfigs: [{ name: 'app', properties: { privateDnsZoneId: zone.id } }] }
}
// Read the service-reported state of the existing local consumer endpoint during the second deployment.
var approved = !publish ? [] : filter(pe.properties.manualPrivateLinkServiceConnections, c =>
  c.properties.?privateLinkServiceConnectionState.?status == 'Approved' && toLower(c.properties.privateLinkServiceId) == toLower(siteId) && c.properties.groupIds == ['sites'])
resource record 'Microsoft.Network/privateDnsZones/A@2024-06-01' = if (publish) {
  parent: zone
  name: consumer && validRecord ? consumerDnsRecord : fail('Only the consumer can publish a relative app A record.')
  properties: {
    ttl: 30
    metadata: resourceTags
    aRecords: [{ ipv4Address: length(approved) == 1 ? endpointIp : fail('Consumer DNS requires an observed Approved manual sites connection to the exact provider web app.') }]
  }
}
resource nic 'Microsoft.Network/networkInterfaces@2024-05-01' = {
  name: 'nic-${name}'
  location: location
  tags: resourceTags
  properties: { ipConfigurations: [{ name: 'local', properties: { privateIPAllocationMethod: 'Dynamic', subnet: { id: '${vnet.id}/subnets/client' } } }] }
}
resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: 'client-${name}'
  location: location
  tags: resourceTags
  identity: { type: 'SystemAssigned' }
  properties: {
    hardwareProfile: { vmSize: 'Standard_B2s' }
    osProfile: {
      computerName: 'client-${name}'
      adminUsername: adminUsername
      linuxConfiguration: { disablePasswordAuthentication: true, ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: sshPublicKey }] } }
    }
    storageProfile: {
      imageReference: { publisher: 'Canonical', offer: 'ubuntu-24_04-lts', sku: 'server', version: 'latest' }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'StandardSSD_LRS' } }
    }
    networkProfile: { networkInterfaces: [{ id: nic.id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
}
resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${name}'
  location: location
  tags: resourceTags
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: nic
  name: 'client-metrics'
  properties: { workspaceId: workspace.id, metrics: [{ category: 'AllMetrics', enabled: true }] }
}
output providerInfo object? = consumer ? null : { tenant_id: tenant().tenantId, site_id: siteId, hostname: app!.properties.defaultHostName }
output privateEndpointId string = pe.id
output clientVm string = vm.name
