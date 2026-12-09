targetScope = 'resourceGroup'

param namePrefix string
param location string
param logAnalyticsWorkspaceId string
param enableGitops bool
param gitopsRepoUrl string
param gitopsRepoBranch string
param gitopsRepoPath string
param enableContainerInsights bool
param tags object

// ---------------------------------------------------------------------------
// Arc-enabled Kubernetes cluster placeholder
// Actual cluster connection is performed via: az connectedk8s connect
// This resource is imported after connection is established.
// ---------------------------------------------------------------------------
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

resource arcK8sCluster 'Microsoft.Kubernetes/connectedClusters@2024-01-01' = {
  name: 'arc-k8s-${namePrefix}'
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  kind: 'ProvisionedCluster'
  properties: {
    agentPublicKeyCertificate: '' // populated by az connectedk8s connect
    distribution: 'generic'
    infrastructure: 'generic'
  }
}

// Container Insights extension
resource containerInsightsExtension 'Microsoft.KubernetesConfiguration/extensions@2023-05-01' = if (enableContainerInsights) {
  name: 'azuremonitor-containers'
  scope: arcK8sCluster
  properties: {
    extensionType: 'Microsoft.AzureMonitor.Containers'
    autoUpgradeMinorVersion: true
    configurationSettings: {
      logAnalyticsWorkspaceResourceID: logAnalyticsWorkspaceId
    }
  }
}

// GitOps (Flux v2) configuration
module fluxConfigAvm 'br/public:avm/res/kubernetes-configuration/flux-configuration:0.3.8' = if (enableGitops && !empty(gitopsRepoUrl)) {
  name: 'avm-${uniqueString(deployment().name, 'gitops-${namePrefix}', 'fluxConfig')}'
  params: {
    clusterName: arcK8sCluster.name
    clusterType: 'connectedCluster'
    name: 'gitops-${namePrefix}'
    scope: 'cluster'
    namespace: 'flux-system'
    sourceKind: 'GitRepository'
    gitRepository: {
      url: gitopsRepoUrl
      repositoryRef: {
        branch: gitopsRepoBranch
      }
      syncIntervalInSeconds: 60
      timeoutInSeconds: 300
    }
    kustomizations: {
      apps: {
        path: gitopsRepoPath
        syncIntervalInSeconds: 60
        retryIntervalInSeconds: 30
        prune: true
      }
    }
    enableTelemetry: enableAvmTelemetry
  }
  dependsOn: [
    containerInsightsExtension
  ]
}

output arcKubernetesClusterId string = arcK8sCluster.id
output arcKubernetesClusterName string = arcK8sCluster.name
