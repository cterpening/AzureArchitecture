targetScope = 'tenant'

@description('Root Management Group ID (Tenant Root Group)')
param rootManagementGroupId string = 'mg-root'

@description('Workload prefix')
param workload string = 'contoso'

type visualizerConfig = {
  repository: string
  subscriptionId: string
  resourceGroupName: string
  location: string
}

@description('Optional read-only GitHub reporting identity in an existing resource group.')
param governanceVisualizer visualizerConfig?

resource platformMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-platform'
  properties: {
    displayName: 'Platform'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

resource workloadsMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-workloads'
  properties: {
    displayName: 'Workloads'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

resource sandboxMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-sandbox'
  properties: {
    displayName: 'Sandbox'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

resource decommissionedMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-decommissioned'
  properties: {
    displayName: 'Decommissioned'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

output platformMgId string = platformMg.id
output workloadsMgId string = workloadsMg.id
output sandboxMgId string = sandboxMg.id
output decommissionedMgId string = decommissionedMg.id

module visualizerIdentity 'visualizer-identity.bicep' = if (governanceVisualizer != null) {
  name: 'govviz-identity-${uniqueString(workloadsMg.id)}'
  scope: resourceGroup(governanceVisualizer!.subscriptionId, governanceVisualizer!.resourceGroupName)
  params: {
    repository: governanceVisualizer!.repository
    location: governanceVisualizer!.location
    identityName: 'id-${workloadsMg.name}-govviz'
  }
}

module visualizerReader 'visualizer-reader.bicep' = if (governanceVisualizer != null) {
  name: 'govviz-reader-${uniqueString(workloadsMg.id)}'
  scope: managementGroup(workloadsMg.name)
  params: {
    principalId: visualizerIdentity!.outputs.principalId
  }
}

output visualizerClientId string? = governanceVisualizer != null ? visualizerIdentity!.outputs.clientId : null
