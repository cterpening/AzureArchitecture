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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var kvName = 'kv-adv-${environment}-${take(uniqueString(resourceGroup().id), 6)}'

var tags = {
  Environment: environment
  Workload: 'kv-advanced'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

// For new vaults the tenantId must match the subscription tenant. Use the original for bringing an existing vault across directories. The module keeps the vault private, with purge protection, RBAC and 90-day soft deletion.
module keyVaultAvm 'br/public:avm/res/key-vault/vault:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, kvName, 'keyVault')}'
  params: {
    name: toLower(tenantId) == toLower(subscription().tenantId)
      ? kvName
      : fail('The vault tenantId must match the deployment subscription tenant.')
    location: location
    tags: tags
    sku: 'premium'
    publicNetworkAccess: 'Disabled'
    enableVaultForDeployment: false
    enableVaultForTemplateDeployment: false
    enableVaultForDiskEncryption: false
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: kvName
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
  dependsOn: [keyVaultAvm]
}

output keyVaultId string = keyVault.id
output keyVaultUri string = keyVault.properties.vaultUri
