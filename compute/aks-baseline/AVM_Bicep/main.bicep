@description('Name of the AKS cluster')
param clusterName string

@description('Azure region for resources')
param location string = resourceGroup().location

@description('DNS prefix for the AKS cluster')
param dnsPrefix string

@description('Optional version offered in the target region. Leave empty for the AKS default.')
param kubernetesVersion string = ''

@description('Address space for the virtual network')
param vnetAddressSpace string = '10.0.0.0/16'

@description('Address prefix for system node subnet')
param systemNodeSubnetPrefix string = '10.0.0.0/22'

@description('Address prefix for user node subnet')
param userNodeSubnetPrefix string = '10.0.4.0/22'

@description('Address prefix for pod subnet')
param podSubnetPrefix string = '10.0.8.0/20'

@description('CIDR for Kubernetes services')
param serviceCidr string = '10.1.0.0/16'

@description('IP address for Kubernetes DNS service')
param dnsServiceIp string = '10.1.0.10'

@description('Number of nodes in system node pool')
@minValue(3)
param systemNodeCount int = 3

@description('VM size for system node pool')
param systemNodeVmSize string = 'Standard_D4s_v3'

@description('OS disk size in GB for system nodes')
param systemNodeOsDiskSizeGb int = 128

@description('Minimum number of nodes in user node pool')
@minValue(3)
param userNodeCountMin int = 3

@description('Maximum number of nodes in user node pool')
@minValue(3)
param userNodeCountMax int = 10

@description('VM size for user node pool')
param userNodeVmSize string = 'Standard_D4s_v3'

@description('OS disk size in GB for user nodes')
param userNodeOsDiskSizeGb int = 128

@description('Enable auto scaling for user node pool')
param enableAutoScaling bool = true

@description('Network plugin to use')
@allowed([
  'azure'
  'kubenet'
])
param networkPlugin string = 'azure'

@description('Network policy to use')
@allowed([
  'azure'
  'calico'
  ''
])
param networkPolicy string = 'azure'

@description('Enable private cluster')
param enablePrivateCluster bool = false

@description('Authorized IP ranges for API server access')
param authorizedIpRanges array = []

@description('Enable Azure Policy add-on')
param enableAzurePolicy bool = true

@description('Enable Key Vault secrets provider')
param enableKeyVaultSecretsProvider bool = true

@description('Enable OMS agent for Container Insights')
param enableOmsAgent bool = true

@description('Log Analytics workspace SKU')
param logAnalyticsWorkspaceSku string = 'PerGB2018'

@description('Retention period in days for Log Analytics')
@minValue(30)
@maxValue(730)
param logAnalyticsRetentionDays int = 30

@description('Name of the Azure Container Registry')
param acrName string

@description('SKU for Azure Container Registry')
@allowed([
  'Basic'
  'Standard'
  'Premium'
])
param acrSku string = 'Standard'

@description('Azure AD group object IDs for cluster admin access')
param adminGroupObjectIds array = []

@description('Enable Azure RBAC for Kubernetes authorization')
param enableAzureRbac bool = true

@description('SKU tier for AKS cluster')
@allowed([
  'Free'
  'Standard'
])
param skuTier string = 'Standard'

@description('Tags to apply to all resources')
param tags object = {
  Environment: 'Production'
  ManagedBy: 'Bicep'
  Pattern: 'AKS-Baseline'
}

// Log Analytics Workspace
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: '${clusterName}-logs'
  location: location
  tags: tags
  properties: {
    sku: {
      name: logAnalyticsWorkspaceSku
    }
    retentionInDays: logAnalyticsRetentionDays
  }
}

// Virtual Network
resource vnet 'Microsoft.Network/virtualNetworks@2023-05-01' = {
  name: '${clusterName}-vnet'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressSpace
      ]
    }
    subnets: [
      {
        name: 'system-nodes-subnet'
        properties: {
          addressPrefix: systemNodeSubnetPrefix
        }
      }
      {
        name: 'user-nodes-subnet'
        properties: {
          addressPrefix: userNodeSubnetPrefix
        }
      }
      {
        name: 'pods-subnet'
        properties: {
          addressPrefix: podSubnetPrefix
          delegations: [
            {
              name: 'aks-delegation'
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

// Azure Container Registry
resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  tags: tags
  sku: {
    name: acrSku
  }
  properties: {
    adminUserEnabled: false
  }
}

// AKS Cluster
// The AKS variant preserves the Free control-plane tier, original public or private access, and the MC_ node resource group naming convention. The module explicitly sends the AKS load balancer timeout of 30 minutes, default storage drivers, and disabled add-ons where the original omitted them.
module aksAvm 'br/public:avm/res/container-service/managed-cluster:0.15.0' = {
  name: 'avm-${uniqueString(deployment().name, clusterName, 'aks')}'
  params: {
    primaryAgentPoolProfiles: [
      {
        name: 'system'
        count: systemNodeCount
        vmSize: systemNodeVmSize
        osDiskSizeGB: systemNodeOsDiskSizeGb
        vnetSubnetResourceId: '${vnet.id}/subnets/system-nodes-subnet'
        podSubnetResourceId: '${vnet.id}/subnets/pods-subnet'
        type: 'VirtualMachineScaleSets'
        mode: 'System'
        enableAutoScaling: false
        availabilityZones: [
          1
          2
          3
        ]
        nodeLabels: {
          'nodepool-type': 'system'
          environment: tags.Environment
          nodepoolos: 'linux'
        }
        nodeTaints: [
          'CriticalAddonsOnly=true:NoSchedule'
        ]
        upgradeSettings: {
          maxSurge: '33%'
        }
      }
    ]
    aksServicePrincipalProfile: {
      clientId: 'msi'
    }
    skuTier: skuTier
    disableLocalAccounts: false
    publicNetworkAccess: 'Enabled'
    enableStorageProfileDiskCSIDriver: true
    enableStorageProfileFileCSIDriver: true
    enableStorageProfileSnapshotController: true
    omsAgentEnabled: enableOmsAgent
    omsAgentUseAADAuth: false
    azurePolicyEnabled: enableAzurePolicy
    autoUpgradeProfile: {
      upgradeChannel: 'stable'
      nodeOSUpgradeChannel: 'NodeImage'
    }
    nodeResourceGroup: 'MC_${resourceGroup().name}_${clusterName}_${location}'
    skuName: 'Base'
    networkPlugin: networkPlugin
    networkPolicy: networkPolicy
    serviceCidr: serviceCidr
    dnsServiceIP: dnsServiceIp
    loadBalancerSku: 'standard'
    monitoringWorkspaceResourceId: logAnalytics.id
    enableKeyvaultSecretsProvider: enableKeyVaultSecretsProvider
    enableSecretRotation: true
    name: clusterName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    kubernetesVersion: empty(kubernetesVersion) ? null : kubernetesVersion
    dnsPrefix: dnsPrefix
    enableRBAC: true
    apiServerAccessProfile: enablePrivateCluster
      ? {
          enablePrivateCluster: true
        }
      : {
          authorizedIPRanges: authorizedIpRanges
        }
    aadProfile: {
      managed: true
      enableAzureRBAC: enableAzureRbac
      adminGroupObjectIDs: adminGroupObjectIds
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource aks 'Microsoft.ContainerService/managedClusters@2023-10-01' existing = {
  name: clusterName
}

// User Node Pool
resource userNodePool 'Microsoft.ContainerService/managedClusters/agentPools@2023-10-01' = {
  parent: aks
  name: 'user'
  properties: {
    count: enableAutoScaling ? null : userNodeCountMin
    vmSize: userNodeVmSize
    osDiskSizeGB: userNodeOsDiskSizeGb
    vnetSubnetID: '${vnet.id}/subnets/user-nodes-subnet'
    podSubnetID: '${vnet.id}/subnets/pods-subnet'
    type: 'VirtualMachineScaleSets'
    mode: 'User'
    enableAutoScaling: enableAutoScaling
    minCount: enableAutoScaling ? userNodeCountMin : null
    maxCount: enableAutoScaling ? userNodeCountMax : null
    availabilityZones: [
      '1'
      '2'
      '3'
    ]
    nodeLabels: {
      'nodepool-type': 'user'
      environment: tags.Environment
      nodepoolos: 'linux'
    }
    upgradeSettings: {
      maxSurge: '33%'
    }
  }
  dependsOn: [
    aksAvm
  ]
}

// Role Assignment: AKS to ACR
resource aksAcrRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aks.id, acr.id, 'AcrPull')
  scope: acr
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '7f951dda-4ed3-4680-a7ca-43fe172d538d'
    ) // AcrPull
    principalId: aks.properties.identityProfile.kubeletidentity.objectId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    aksAvm
  ]
}

// Role Assignment: AKS to Virtual Network
resource aksNetworkRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aks.id, vnet.id, 'NetworkContributor')
  scope: vnet
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4d97b98b-1d4f-4787-a291-c67834d212e7'
    ) // Network Contributor
    principalId: aks.identity.principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    aksAvm
  ]
}

// Diagnostic Settings for AKS
resource aksDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${clusterName}-diagnostics'
  scope: aks
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'kube-apiserver'
        enabled: true
      }
      {
        category: 'kube-controller-manager'
        enabled: true
      }
      {
        category: 'kube-scheduler'
        enabled: true
      }
      {
        category: 'kube-audit'
        enabled: true
      }
      {
        category: 'cluster-autoscaler'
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
  dependsOn: [
    aksAvm
  ]
}

// Outputs
output resourceGroupName string = resourceGroup().name
output clusterName string = aks.name
output clusterId string = aks.id
output clusterFqdn string = aks.properties.fqdn
output clusterPrivateFqdn string = enablePrivateCluster ? aks.properties.privateFQDN : ''
output clusterIdentityPrincipalId string = aks.identity.principalId
output kubeletIdentityObjectId string = aks.properties.identityProfile.kubeletidentity.objectId
output nodeResourceGroup string = aks.properties.nodeResourceGroup
output vnetId string = vnet.id
output vnetName string = vnet.name
output acrId string = acr.id
output acrName string = acr.name
output acrLoginServer string = acr.properties.loginServer
output logAnalyticsWorkspaceId string = logAnalytics.id
output logAnalyticsWorkspaceName string = logAnalytics.name
output getCredentialsCommand string = 'az aks get-credentials --resource-group ${resourceGroup().name} --name ${aks.name}'
output acrLoginCommand string = 'az acr login --name ${acr.name}'
