@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Tenant ID')
param tenantId string = subscription().tenantId
@description('Owner')
param owner string = 'security-team@example.com'
@description('Cost center')
param costCenter string = 'CC-SEC-001'

@description('Optional configuration for certificate issuance and renewal on a Windows hybrid worker.')
param certificateLifecycle object = {}

@secure()
@description('Automation webhook for certificate near-expiry events. The scheduled reconciliation works independently.')
param certificateExpiryWebhookUrl string = ''

var kvName = 'kv-adv-${environment}-${take(uniqueString(resourceGroup().id), 6)}'

var tags = {
  Environment: environment
  Workload: 'kv-advanced'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: kvName
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    sku: {
      family: 'A'
      name: 'premium'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    publicNetworkAccess: 'disabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
  }
}

module certificateWorker '../certificate-lifecycle/deployment.json' = if (!empty(certificateLifecycle)) {
  name: 'certificate-lifecycle'
  params: {
    location: location
    tags: tags
    vaultId: keyVault.id
    vaultUri: keyVault.properties.vaultUri
    worker: loadFileAsBase64('../certificate-lifecycle/renew.py')
    expiryWebhookUrl: certificateExpiryWebhookUrl
    profile: startsWith(certificateLifecycle.launcherUri, 'https://') ? certificateLifecycle : fail('The launcher requires an HTTPS URI.')
  }
}

output keyVaultId string = keyVault.id
output keyVaultUri string = keyVault.properties.vaultUri
