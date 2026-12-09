targetScope = 'subscription'

type registryTarget = {
  subscriptionId: string
  resourceGroup: string
  registry: string
  kubeletPrincipalId: string
}
@sealed()
type releaseTargets = {
  staging: registryTarget
  production: registryTarget
}

param targets releaseTargets
var stages = [targets.staging, targets.production]

module pulls 'registry-access.bicep' = [for target in stages: {
  name: 'release-pull-${uniqueString(target.subscriptionId, target.resourceGroup, target.registry, target.kubeletPrincipalId)}'
  scope: resourceGroup(target.subscriptionId, target.resourceGroup)
  params: {
    registryName: target.registry
    kubeletPrincipalId: target.kubeletPrincipalId
  }
}]
