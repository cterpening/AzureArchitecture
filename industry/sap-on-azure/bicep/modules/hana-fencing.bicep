param names string[]
param principals string[]
param appNames string[] = []
param appPrincipals string[] = []

resource discovery 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: guid(resourceGroup().id, 'hana-fence-discovery')
  properties: {
    roleName: 'SAP HANA fence discovery ${uniqueString(resourceGroup().id)}'
    type: 'CustomRole'
    assignableScopes: [resourceGroup().id]
    permissions: [{
      actions: ['Microsoft.Compute/virtualMachines/read','Microsoft.Compute/virtualMachines/instanceView/read']
      notActions: []
      dataActions: []
      notDataActions: []
    }]
  }
}
resource readers 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (hostname,i) in names: {
  name: guid(resourceGroup().id, principals[i], discovery.id)
  properties: {
    roleDefinitionId: discovery.id
    principalId: principals[i]
    principalType: 'ServicePrincipal'
  }
}]
resource role 'Microsoft.Authorization/roleDefinitions@2022-04-01' = {
  name: guid(resourceGroup().id, 'hana-peer-fencing')
  properties: {
    roleName: 'SAP HANA peer fencing ${uniqueString(resourceGroup().id)}'
    type: 'CustomRole'
    description: 'Allow the SAP cluster to inspect and power-cycle its assigned peer VM.'
    assignableScopes: [resourceGroup().id]
    permissions: [{
      actions: [
        'Microsoft.Compute/virtualMachines/read'
        'Microsoft.Compute/virtualMachines/instanceView/read'
        'Microsoft.Compute/virtualMachines/powerOff/action'
        'Microsoft.Compute/virtualMachines/start/action'
      ]
      notActions: []
      dataActions: []
      notDataActions: []
    }]
  }
}
resource peer 'Microsoft.Compute/virtualMachines@2023-07-01' existing = [for target in names: { name: target }]
resource grants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (target,i) in names: {
  scope: peer[i]
  name: guid(peer[i].id, principals[1-i], role.id)
  properties: {
    roleDefinitionId: role.id
    principalId: principals[1-i]
    principalType: 'ServicePrincipal'
  }
}]

resource appPeer 'Microsoft.Compute/virtualMachines@2023-07-01' existing = [for target in appNames: { name: target }]
resource appPower 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (target,i) in appNames: {
  scope: appPeer[i]
  name: guid(appPeer[i].id,appPrincipals[1-i],role.id)
  properties: { roleDefinitionId: role.id, principalId: appPrincipals[1-i], principalType: 'ServicePrincipal' }
}]
resource appRead 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for (target,i) in appNames: {
  name: guid(resourceGroup().id,appPrincipals[i],discovery.id)
  properties: { roleDefinitionId: discovery.id, principalId: appPrincipals[i], principalType: 'ServicePrincipal' }
}]
