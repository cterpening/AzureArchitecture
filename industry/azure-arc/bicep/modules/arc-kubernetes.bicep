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
resource fluxConfig 'Microsoft.KubernetesConfiguration/fluxConfigurations@2023-05-01' = if (enableGitops && !empty(gitopsRepoUrl)) {
  name: 'gitops-${namePrefix}'
  scope: arcK8sCluster
  properties: {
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
  }
  dependsOn: [containerInsightsExtension]
}

output arcKubernetesClusterId string = arcK8sCluster.id
output arcKubernetesClusterName string = arcK8sCluster.name
