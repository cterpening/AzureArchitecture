param clusterName string
param settings object

resource cluster 'Microsoft.Kubernetes/connectedClusters@2024-01-01' existing = { name: clusterName }
resource delivery 'Microsoft.KubernetesConfiguration/fluxConfigurations@2025-04-01' = {
  scope: cluster
  name: 'adaptive-dispatch'
  properties: {
    namespace: settings.namespace
    scope: 'namespace'
    sourceKind: 'GitRepository'
    gitRepository: {
      url: settings.repository
      repositoryRef: { commit: settings.commit }
      syncIntervalInSeconds: 60
    }
    kustomizations: {
      platform: { path: '${settings.path}/platform', prune: false, force: false, wait: true }
      application: {
        path: '${settings.path}/application'
        dependsOn: [ { kustomizationName: 'platform' } ]
        prune: false
        force: false
        wait: true
      }
    }
  }
}
