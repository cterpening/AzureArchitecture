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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

module platformMgAvm 'br/public:avm/res/management/management-group:0.2.0' = {
  name: 'avm-${uniqueString(deployment().name, 'mg-${workload}-platform', 'platformMg')}'
  scope: managementGroup(last(split(
    tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId),
    '/'
  )))
  params: {
    parentId: last(split(tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId), '/'))
    name: 'mg-${workload}-platform'
    displayName: 'Platform'
    enableTelemetry: enableAvmTelemetry
  }
}

resource platformMg 'Microsoft.Management/managementGroups@2023-04-01' existing = {
  name: 'mg-${workload}-platform'
}

module workloadsMgAvm 'br/public:avm/res/management/management-group:0.2.0' = {
  name: 'avm-${uniqueString(deployment().name, 'mg-${workload}-workloads', 'workloadsMg')}'
  scope: managementGroup(last(split(
    tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId),
    '/'
  )))
  params: {
    parentId: last(split(tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId), '/'))
    name: 'mg-${workload}-workloads'
    displayName: 'Workloads'
    enableTelemetry: enableAvmTelemetry
  }
}

resource workloadsMg 'Microsoft.Management/managementGroups@2023-04-01' existing = {
  name: 'mg-${workload}-workloads'
}

module sandboxMgAvm 'br/public:avm/res/management/management-group:0.2.0' = {
  name: 'avm-${uniqueString(deployment().name, 'mg-${workload}-sandbox', 'sandboxMg')}'
  scope: managementGroup(last(split(
    tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId),
    '/'
  )))
  params: {
    parentId: last(split(tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId), '/'))
    name: 'mg-${workload}-sandbox'
    displayName: 'Sandbox'
    enableTelemetry: enableAvmTelemetry
  }
}

resource sandboxMg 'Microsoft.Management/managementGroups@2023-04-01' existing = {
  name: 'mg-${workload}-sandbox'
}

module decommissionedMgAvm 'br/public:avm/res/management/management-group:0.2.0' = {
  name: 'avm-${uniqueString(deployment().name, 'mg-${workload}-decommissioned', 'decommissionedMg')}'
  scope: managementGroup(last(split(
    tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId),
    '/'
  )))
  params: {
    parentId: last(split(tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId), '/'))
    name: 'mg-${workload}-decommissioned'
    displayName: 'Decommissioned'
    enableTelemetry: enableAvmTelemetry
  }
}

resource decommissionedMg 'Microsoft.Management/managementGroups@2023-04-01' existing = {
  name: 'mg-${workload}-decommissioned'
}

output platformMgId string = platformMg.id
output workloadsMgId string = workloadsMg.id
output sandboxMgId string = sandboxMg.id
output decommissionedMgId string = decommissionedMg.id

module visualizerIdentity '../bicep/visualizer-identity.bicep' = if (governanceVisualizer != null) {
  name: 'govviz-identity-${uniqueString(workloadsMg.id)}'
  scope: resourceGroup(governanceVisualizer!.subscriptionId, governanceVisualizer!.resourceGroupName)
  params: {
    repository: governanceVisualizer!.repository
    location: governanceVisualizer!.location
    identityName: 'id-${workloadsMg.name}-govviz'
  }
  dependsOn: [
    workloadsMgAvm
  ]
}

module visualizerReader '../bicep/visualizer-reader.bicep' = if (governanceVisualizer != null) {
  name: 'govviz-reader-${uniqueString(workloadsMg.id)}'
  scope: managementGroup(workloadsMg.name)
  params: {
    principalId: visualizerIdentity!.outputs.principalId
  }
  dependsOn: [
    workloadsMgAvm
  ]
}

output visualizerClientId string? = governanceVisualizer != null ? visualizerIdentity!.outputs.clientId : null
