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
param owner string = 'AI-Team'
param costCenter string = 'AI-ML'
@description('Optional version offered in the target region. Leave empty for the AKS default.')
param kubernetesVersion string = ''
param cpuNodeCount int = 2
param cpuNodeVmSku string = 'Standard_D4s_v3'
param enableGpuNodes bool = false
param gpuNodeCount int = 1
param gpuNodeVmSku string = 'Standard_NC6s_v3'
param vnetAddressPrefix string = '10.30.0.0/16'
param aksSubnetPrefix string = '10.30.1.0/24'
param podSubnetPrefix string = '10.30.2.0/24'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var commonTags = union(tags, {
  Environment: environment
  Workload: projectName
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Confidential'
})

var aksName = 'aks-${projectName}-${environment}-${resourceSuffix}'
var acrName = 'acr${projectName}${resourceSuffix}'
var keyVaultName = 'kv-${projectName}-${environment}-${resourceSuffix}'
var logAnalyticsName = 'log-${projectName}-${environment}-${resourceSuffix}'
var vnetName = 'vnet-${projectName}-${environment}-${resourceSuffix}'
var identityName = 'id-${projectName}-${environment}-${resourceSuffix}'
var openAiName = 'ai-${projectName}-${environment}-${resourceSuffix}'
var storageName = 'st${projectName}${resourceSuffix}'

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

resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  tags: commonTags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
  }
}

module openAiAvm 'br/public:avm/res/cognitive-services/account:0.19.3' = {
  name: 'avm-${uniqueString(deployment().name, openAiName, 'openAi')}'
  params: {
    disableLocalAuth: false
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: 'Enabled'
    name: openAiName
    location: location
    tags: commonTags
    kind: 'OpenAI'
    sku: 'S0'
    customSubDomainName: openAiName
    enableTelemetry: enableAvmTelemetry
  }
}

resource openAi 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = {
  name: openAiName
}

resource gpt4oDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-05-01' = {
  parent: openAi
  name: 'gpt-4o'
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o'
      version: '2024-11-20' // rev B: pinned from 2024-05-13
    }
    raiPolicyName: 'Microsoft.Default'
  }
  sku: {
    name: 'Standard'
    capacity: 10
  }
  dependsOn: [
    openAiAvm
  ]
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

var systemPoolProfile = {
  name: 'system'
  count: cpuNodeCount
  vmSize: cpuNodeVmSku
  osDiskSizeGB: 128
  vnetSubnetID: '${vnet.id}/subnets/snet-aks-nodes'
  podSubnetID: '${vnet.id}/subnets/snet-aks-pods'
  mode: 'System'
  availabilityZones: ['1', '2', '3']
  nodeTaints: ['CriticalAddonsOnly=true:NoSchedule']
}

var cpuWorkerPoolProfile = {
  name: 'cpuworkers'
  count: cpuNodeCount
  vmSize: cpuNodeVmSku
  osDiskSizeGB: 128
  vnetSubnetID: '${vnet.id}/subnets/snet-aks-nodes'
  podSubnetID: '${vnet.id}/subnets/snet-aks-pods'
  mode: 'User'
  availabilityZones: ['1', '2', '3']
  nodeLabels: {
    'workload-type': 'inference'
  }
}

var gpuWorkerPoolProfile = {
  name: 'gpu'
  count: gpuNodeCount
  vmSize: gpuNodeVmSku
  osDiskSizeGB: 256
  vnetSubnetID: '${vnet.id}/subnets/snet-aks-nodes'
  podSubnetID: '${vnet.id}/subnets/snet-aks-pods'
  mode: 'User'
  availabilityZones: ['1', '2', '3']
  nodeLabels: {
    'workload-type': 'training'
    'accelerator': 'nvidia-gpu'
  }
  nodeTaints: ['nvidia.com/gpu=true:NoSchedule']
}

resource aks 'Microsoft.ContainerService/managedClusters@2024-01-01' = {
  name: aksName
  location: location
  tags: commonTags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identity.id}': {}
    }
  }
  properties: {
    dnsPrefix: '${projectName}-${environment}'
    ...(empty(kubernetesVersion) ? {} : { kubernetesVersion: kubernetesVersion })
    agentPoolProfiles: enableGpuNodes
      ? [systemPoolProfile, cpuWorkerPoolProfile, gpuWorkerPoolProfile]
      : [systemPoolProfile, cpuWorkerPoolProfile]
    networkProfile: {
      networkPlugin: 'azure'
      networkPluginMode: 'overlay'
      networkPolicy: 'cilium'
      loadBalancerSku: 'standard'
    }
    addonProfiles: {
      omsagent: {
        enabled: true
        config: {
          logAnalyticsWorkspaceResourceID: logAnalytics.id
        }
      }
      azurepolicy: {
        enabled: true
      }
      azureKeyvaultSecretsProvider: {
        enabled: true
        config: {
          enableSecretRotation: 'true'
          rotationPollInterval: '2m'
        }
      }
    }
    aadProfile: {
      managed: true
      enableAzureRBAC: true
    }
    autoUpgradeProfile: {
      upgradeChannel: 'patch'
    }
    oidcIssuerProfile: {
      enabled: true
    }
    securityProfile: {
      workloadIdentity: {
        enabled: true
      }
    }
  }
}

output aksClusterId string = aks.id
output openAiEndpoint string = openAi.properties.endpoint
output acrLoginServer string = acr.properties.loginServer
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
output oidcIssuerUrl string = aks.properties.oidcIssuerProfile.issuerURL
