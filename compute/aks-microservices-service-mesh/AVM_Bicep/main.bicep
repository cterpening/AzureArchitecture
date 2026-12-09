targetScope = 'resourceGroup'

@description('Project name (lowercase alphanumeric, max 12 chars)')
@minLength(3)
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

param location string = resourceGroup().location
param resourceSuffix string = uniqueString(resourceGroup().id)

@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

param tags object = {}
param owner string = 'Platform-Team'
param costCenter string = 'Engineering'
@description('Optional version offered in the target region. Leave empty for the AKS default.')
param kubernetesVersion string = ''
param systemNodeCount int = 3
param systemNodeVmSku string = 'Standard_D4s_v3'
param userNodeCount int = 3
param userNodeVmSku string = 'Standard_D4s_v3'
param enableAutoScaling bool = true
param nodeMinCount int = 1
param nodeMaxCount int = 10
param enableIstio bool = true
param enableIngressGateway bool = true
param vnetAddressPrefix string = '10.10.0.0/16'
param aksSubnetPrefix string = '10.10.1.0/24'
param podSubnetPrefix string = '10.10.2.0/24'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
})

var aksClusterName = 'aks-${projectName}-${environment}-${resourceSuffix}'
var acrName = 'acr${projectName}${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var identityName = 'id-${projectName}-${environment}-${resourceSuffix}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: commonTags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
  tags: commonTags
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-06-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressPrefix]
    }
    subnets: [
      {
        name: 'snet-aks-nodes'
        properties: {
          addressPrefix: aksSubnetPrefix
        }
      }
      {
        name: 'snet-aks-pods'
        properties: {
          addressPrefix: podSubnetPrefix
          delegations: [
            {
              name: 'aks-pod-delegation'
              properties: {
                serviceName: 'Microsoft.ContainerService/managedClusters'
              }
            }
          ]
        }
      }
    ]
  }
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  tags: commonTags
  sku: {
    name: 'Premium'
  }
  properties: {
    adminUserEnabled: false
  }
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: keyVaultName
  location: location
  tags: commonTags
  properties: {
    tenantId: subscription().tenantId
    sku: {
      name: 'standard'
      family: 'A'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
  }
}

// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, aksClusterName, 'aks')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        name: 'system'
        count: enableAutoScaling ? null : systemNodeCount
        minCount: enableAutoScaling ? nodeMinCount : null
        maxCount: enableAutoScaling ? nodeMaxCount : null
        enableAutoScaling: enableAutoScaling
        vmSize: systemNodeVmSku
        osDiskSizeGB: 128
        vnetSubnetResourceId: '${vnet.id}/subnets/snet-aks-nodes'
        podSubnetResourceId: '${vnet.id}/subnets/snet-aks-pods'
        mode: 'System'
        availabilityZones: [1, 2, 3]
        nodeTaints: ['CriticalAddonsOnly=true:NoSchedule']
      }
      {
        name: 'user'
        count: enableAutoScaling ? null : userNodeCount
        minCount: enableAutoScaling ? nodeMinCount : null
        maxCount: enableAutoScaling ? nodeMaxCount : null
        enableAutoScaling: enableAutoScaling
        vmSize: userNodeVmSku
        osDiskSizeGB: 128
        vnetSubnetResourceId: '${vnet.id}/subnets/snet-aks-nodes'
        podSubnetResourceId: '${vnet.id}/subnets/snet-aks-pods'
        mode: 'User'
        availabilityZones: [1, 2, 3]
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
    azurePolicyEnabled: true
    autoUpgradeProfile: {
      upgradeChannel: 'patch'
    }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${aksClusterName}_${location}'
    networkPlugin: 'azure'
    networkPluginMode: 'overlay'
    networkPolicy: 'cilium'
    loadBalancerSku: 'standard'
    outboundType: 'loadBalancer'
    enableOidcIssuerProfile: true
    monitoringWorkspaceResourceId: logAnalytics.id
    enableKeyvaultSecretsProvider: true
    enableSecretRotation: true
    name: aksClusterName
    location: location
    tags: commonTags
    managedIdentities: {
      userAssignedResourceIds: [
        identity.id
      ]
    }
    dnsPrefix: '${projectName}-${environment}'
    kubernetesVersion: empty(kubernetesVersion) ? null : kubernetesVersion
    aadProfile: {
      managed: true
      enableAzureRBAC: true
    }
    serviceMeshProfile: enableIstio
      ? {
          mode: 'Istio'
          istio: {
            components: {
              ingressGateways: enableIngressGateway
                ? [
                    {
                      enabled: true
                      mode: 'External'
                    }
                  ]
                : []
            }
          }
        }
      : null
    securityProfile: {
      workloadIdentity: {
        enabled: true
      }
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource aks 'Microsoft.ContainerService/managedClusters@2024-01-01' existing = {
  name: aksClusterName
}

output aksClusterId string = aks.id
output aksClusterName string = aks.name
output acrLoginServer string = acr.properties.loginServer
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
output managedIdentityPrincipalId string = identity.properties.principalId
output oidcIssuerUrl string = aks.properties.oidcIssuerProfile.issuerURL
