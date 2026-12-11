targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'aks-wi'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center')
param costCenter string = 'CC-K8S-001'

@description('Optional version offered in the target region. Leave empty for the AKS default.')
param kubernetesVersion string = ''

@description('Tenant ID')
param tenantId string = subscription().tenantId

@description('Kubernetes namespace for service account')
param k8sNamespace string = 'default'

@description('Kubernetes service account name')
param k8sServiceAccountName string = 'workload-sa'

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var prefix = 'aks-wi-${environment}'

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${prefix}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// ---------------------------------------------------------------------------
// AKS Cluster with OIDC + Workload Identity
// ---------------------------------------------------------------------------
// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksClusterAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, 'aks-${prefix}', 'aksCluster')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        availabilityZones: []
        name: 'system'
        count: 2
        vmSize: 'Standard_D2s_v3'
        mode: 'System'
        upgradeSettings: {
          maxSurge: '10%'
        }
      }
    ]
    skuTier: 'Free'
    disableLocalAccounts: false
    publicNetworkAccess: 'Enabled'
    enableStorageProfileDiskCSIDriver: true
    enableStorageProfileFileCSIDriver: true
    enableStorageProfileSnapshotController: true
    omsAgentEnabled: true
    omsAgentUseAADAuth: false
    azurePolicyEnabled: false
    autoUpgradeProfile: { upgradeChannel: 'none' }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${'aks-${prefix}'}_${location}'
    networkPlugin: 'azure'
    loadBalancerSku: 'standard'
    enableOidcIssuerProfile: true
    monitoringWorkspaceResourceId: logAnalytics.id
    name: 'aks-${prefix}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    dnsPrefix: 'aks-wi-${environment}'
    kubernetesVersion: empty(kubernetesVersion) ? null : kubernetesVersion
    securityProfile: {
      workloadIdentity: {
        enabled: true
      }
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource aksCluster 'Microsoft.ContainerService/managedClusters@2023-10-01' existing = {
  name: 'aks-${prefix}'
}

// ---------------------------------------------------------------------------
// User-Assigned Managed Identity (Workload Identity)
// ---------------------------------------------------------------------------
resource workloadIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${prefix}-workload'
  location: location
  tags: tags
}

// ---------------------------------------------------------------------------
// Federated Identity Credential
// ---------------------------------------------------------------------------
resource federatedCredential 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  name: 'fic-${prefix}-workload'
  parent: workloadIdentity
  properties: {
    audiences: [
      'api://AzureADTokenExchange'
    ]
    issuer: aksCluster.properties.oidcIssuerProfile.issuerURL
    subject: 'system:serviceaccount:${k8sNamespace}:${k8sServiceAccountName}'
  }
  dependsOn: [
    aksClusterAvm
  ]
}

// ---------------------------------------------------------------------------
// Key Vault (RBAC authorization)
// ---------------------------------------------------------------------------
resource keyVault 'Microsoft.KeyVault/vaults@2022-07-01' = {
  name: 'kv-${prefix}'
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    softDeleteRetentionInDays: 7
    enableSoftDelete: true
    enableRbacAuthorization: true
  }
}

// ---------------------------------------------------------------------------
// Diagnostic Settings
// ---------------------------------------------------------------------------
resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-kv'
  scope: keyVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output aksClusterName string = aksCluster.name
output oidcIssuerUrl string = aksCluster.properties.oidcIssuerProfile.issuerURL
output workloadIdentityClientId string = workloadIdentity.properties.clientId
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsId string = logAnalytics.id

@description('Optional Premium Service Bus namespace and existing Azure SQL Managed Instance endpoint for bounded transfer jobs.')
param transactionBatch {
  namespaceName: string
  sqlHost: string
  database: string
}?

module batch '../bicep/transaction-batch.bicep' = if (transactionBatch != null) {
  name: 'jms-batch-worker'
  params: {
    location: location
    prefix: prefix
    tags: tags
    brokerName: transactionBatch!.namespaceName
    issuer: aksCluster.properties.oidcIssuerProfile.issuerURL
  }
}
output transactionBatchContract object = transactionBatch != null ? {
  brokerHost: '${transactionBatch!.namespaceName}.servicebus.windows.net'
  queue: 'transfers'
  clientId: batch!.outputs.clientId
  principalId: batch!.outputs.principalId
  sqlHost: transactionBatch!.sqlHost
  database: transactionBatch!.database
} : {}
