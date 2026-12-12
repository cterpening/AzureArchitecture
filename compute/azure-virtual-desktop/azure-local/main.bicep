param name string = 'local-avd'
param location string = resourceGroup().location
param pilotGroupId string
param logAnalyticsWorkspaceId string
param tags object = {}

var labels = union({
  Environment: 'Pilot'
  Workload: 'AzureLocalAVD'
  ManagedBy: 'Bicep'
  Owner: 'DesktopOperations'
  CostCenter: 'IT'
  DataClassification: 'Confidential'
}, tags)
resource pool 'Microsoft.DesktopVirtualization/hostPools@2024-04-03' = {
  name: '${name}-pool'
  location: location
  tags: labels
  properties: { hostPoolType: 'Pooled', loadBalancerType: 'BreadthFirst', preferredAppGroupType: 'RailApplications', maxSessionLimit: 10 }
}
resource apps 'Microsoft.DesktopVirtualization/applicationGroups@2024-04-03' = {
  name: '${name}-apps'
  location: location
  tags: labels
  properties: { hostPoolArmPath: pool.id, applicationGroupType: 'RemoteApp', friendlyName: 'Azure Local applications' }
}
resource pad 'Microsoft.DesktopVirtualization/applicationGroups/applications@2024-04-03' = {
  parent: apps
  name: 'profile-pad'
  properties: {
    applicationType: 'InBuilt'
    friendlyName: 'Profile Pad'
    filePath: 'C:\\Program Files\\AvdPilot\\ProfilePad.exe'
    iconPath: 'C:\\Program Files\\AvdPilot\\ProfilePad.exe'
    iconIndex: 0
    commandLineSetting: 'DoNotAllow'
    showInPortal: true
  }
}
resource workspace 'Microsoft.DesktopVirtualization/workspaces@2024-04-03' = {
  name: '${name}-workspace'
  location: location
  tags: labels
  properties: { applicationGroupReferences: [apps.id], friendlyName: 'Azure Local' }
}
var userRole = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '1d18fff3-a72a-46b5-b4a9-0b38a3cd7e63')
resource access 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: apps
  name: guid(apps.id, pilotGroupId, userRole)
  properties: { roleDefinitionId: userRole, principalId: pilotGroupId, principalType: 'Group' }
}
resource observer 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${name}-observer'
  location: location
  tags: labels
}
var reader = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
resource readPool 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: pool
  name: guid(pool.id, observer.id, reader)
  properties: { roleDefinitionId: reader, principalId: observer.properties.principalId, principalType: 'ServicePrincipal' }
}
resource health 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: pool
  name: 'broker'
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [for category in ['Connection', 'Checkpoint', 'Management', 'Error']: { category: category, enabled: true }]
  }
}
output enrollment object = { poolId: pool.id, appId: pad.id, workspaceId: workspace.id }
