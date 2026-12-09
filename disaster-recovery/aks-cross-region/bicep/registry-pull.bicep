param registryName string
param kubeletPrincipalId string
param useAbac bool

resource registry 'Microsoft.ContainerRegistry/registries@2025-11-01' existing = {
  name: registryName
}

// AKS uses the kubelet identity to pull images. The required reader role follows the registry's authorization mode.
var roleDefinitionId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', useAbac
  ? 'b93aa761-3e63-49ed-ac28-beffa264f7ac'
  : '7f951dda-4ed3-4680-a7ca-43fe172d538d')

resource pull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: registry
  name: guid(registry.id, kubeletPrincipalId, roleDefinitionId)
  properties: {
    principalId: kubeletPrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: roleDefinitionId
  }
}
