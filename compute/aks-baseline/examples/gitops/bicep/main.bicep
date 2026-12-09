@description('Existing managed-identity AKS cluster in this resource group.')
param clusterName string
@description('Read-only HTTPS or SSH URL of the protected configuration repository.')
param repositoryUrl string
param branch string = 'main'
param configurationPath string = './compute/aks-baseline/examples/gitops/config'
@description('Optional Git credential secret pre-created in both delivery namespaces.')
param sourceSecretName string = ''

resource aks 'Microsoft.ContainerService/managedClusters@2024-10-01' existing = {
  name: clusterName
}

resource flux 'Microsoft.KubernetesConfiguration/extensions@2023-05-01' = {
  scope: aks
  name: 'flux'
  properties: {
    extensionType: 'microsoft.flux'
    releaseTrain: 'Stable'
    autoUpgradeMinorVersion: true
  }
}

var stages = ['staging', 'production']
resource delivery 'Microsoft.KubernetesConfiguration/fluxConfigurations@2025-04-01' = [for stage in stages: {
  scope: aks
  name: 'delivery-${stage}'
  properties: {
    namespace: 'delivery-${stage}'
    scope: 'namespace'
    sourceKind: 'GitRepository'
    suspend: false
    gitRepository: union({
      url: repositoryUrl
      repositoryRef: { branch: branch }
      syncIntervalInSeconds: 60
      timeoutInSeconds: 60
    }, empty(sourceSecretName) ? {} : { localAuthRef: sourceSecretName })
    kustomizations: {
      workload: {
        path: '${configurationPath}/${stage}'
        prune: true
        force: false
        wait: true
        syncIntervalInSeconds: 60
        retryIntervalInSeconds: 60
        timeoutInSeconds: 180
      }
    }
  }
  dependsOn: [flux]
}]
