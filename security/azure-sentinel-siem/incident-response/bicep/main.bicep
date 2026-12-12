@minLength(3)
@maxLength(25)
param prefix string
param location string = resourceGroup().location
param workspaceName string
param automationName string
param storageName string
param subjectId string
param approverGroupId string
param applicationIdentityId string
param sentinelServicePrincipalId string
param enableRule bool = false
@minValue(1)
@maxValue(1000)
param ruleOrder int = 100
param owner string
param costCenter string
param environment string

var release = loadJsonContent('../release.json')
var roles = loadJsonContent('../roles.json')
var workspaceId = resourceId('Microsoft.OperationalInsights/workspaces', workspaceName)
var containerNames = ['approvals', 'blocks', 'receipts']
var principalIds = map(
  [subjectId, approverGroupId, applicationIdentityId, sentinelServicePrincipalId],
  id => toLower(id)
)
var allowedApprover = length(union(principalIds, [])) == 4 ? approverGroupId : fail('Separate the pilot, approvers and workload identity.')

var tags = {
  Environment: environment
  Owner: owner
  Workload: 'sentinel-pilot-response'
  ManagedBy: 'Bicep'
  CostCenter: costCenter
  DataClassification: 'Restricted'
}
resource account 'Microsoft.Automation/automationAccounts@2024-10-23' existing = { name: automationName }
resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = { name: workspaceName }
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}
resource containers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = [
  for c in containerNames: {
    parent: blobs
    name: c
    properties: { publicAccess: 'None' }
  }
]
resource runtime 'Microsoft.Automation/automationAccounts/runtimeEnvironments@2024-10-23' = {
  parent: account
  name: '${prefix}-ps74'
  location: location
  tags: tags
  properties: { runtime: { language: 'PowerShell', version: '7.4' } }
}
resource runbook 'Microsoft.Automation/automationAccounts/runbooks@2024-10-23' = {
  parent: account
  name: '${prefix}-response'
  location: location
  tags: tags
  properties: {
    runbookType: 'PowerShell'
    runtimeEnvironment: runtime.name
    logVerbose: false
    logProgress: false
    publishContentLink: { uri: release.uri, contentHash: { algorithm: 'SHA256', value: release.sha256 } }
  }
}
resource connection 'Microsoft.Web/connections@2016-06-01' = {
  name: '${prefix}-sentinel'
  location: location
  tags: tags
  properties: {
    displayName: '${prefix}-sentinel'
    // Microsoft Sentinel uses the Alternative connection type for managed identity authentication.
    #disable-next-line BCP037
    parameterValueType: 'Alternative'
    api: { id: subscriptionResourceId('Microsoft.Web/locations/managedApis', location, 'azuresentinel') }
  }
}
resource playbook 'Microsoft.Logic/workflows@2019-05-01' = {
  name: '${prefix}-response'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {
    state: 'Enabled'
    definition: loadJsonContent('../workflow.json')
    parameters: {
      '$connections': {
        value: {
          azuresentinel: {
            connectionId: connection.id
            connectionName: connection.name
            id: subscriptionResourceId('Microsoft.Web/locations/managedApis', location, 'azuresentinel')
            connectionProperties: { authentication: { type: 'ManagedServiceIdentity' } }
          }
        }
      }
      workspaceId: { value: workspace.id }
      automationId: { value: account.id }
      subjectId: { value: subjectId }
      storageAccount: { value: storage.name }
      runbookName: { value: runbook.name }
    }
  }
}
var grants = [
  { container: 0, actor: 'automation', role: roles.blobReader, kind: 'ServicePrincipal' }
  { container: 1, actor: 'automation', role: roles.blobWriter, kind: 'ServicePrincipal' }
  { container: 2, actor: 'automation', role: roles.blobWriter, kind: 'ServicePrincipal' }
  { container: 0, actor: 'approvers', role: roles.blobWriter, kind: 'Group' }
  { container: 1, actor: 'application', role: roles.blobReader, kind: 'ServicePrincipal' }
]
resource blobGrants 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for g in grants: {
    scope: containers[g.container]
    name: guid(
      containers[g.container].id,
      g.role,
      g.actor == 'automation' ? account.id : (g.actor == 'approvers' ? allowedApprover : applicationIdentityId)
    )
    properties: {
      principalId: g.actor == 'automation'
        ? account.identity.principalId
        : (g.actor == 'approvers' ? allowedApprover : applicationIdentityId)
      principalType: g.kind
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', g.role)
    }
  }
]
resource readIncidents 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: workspace
  name: guid(workspace.id, playbook.id, roles.sentinelReader)
  properties: {
    principalId: playbook.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.sentinelReader)
  }
}
resource startJobs 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: account
  name: guid(account.id, playbook.id, roles.jobOperator)
  properties: {
    principalId: playbook.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.jobOperator)
  }
}
resource readRunbook 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: runbook
  name: guid(runbook.id, playbook.id, roles.runbookOperator)
  properties: {
    principalId: playbook.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.runbookOperator)
  }
}
resource startPlaybook 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, sentinelServicePrincipalId, roles.automationContributor)
  properties: {
    principalId: sentinelServicePrincipalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.automationContributor)
  }
}
resource automationRule 'Microsoft.SecurityInsights/automationRules@2024-03-01' = {
  scope: workspace
  name: guid(workspaceId, prefix, 'pilot-incident-created')
  properties: {
    displayName: '${prefix} pilot incident response'
    order: ruleOrder
    triggeringLogic: {
      isEnabled: enableRule
      triggersOn: 'Incidents'
      triggersWhen: 'Created'
      conditions: [
        {
          conditionType: 'Property'
          conditionProperties: {
            propertyName: 'IncidentTitle'
            operator: 'Equals'
            propertyValues: ['Approved pilot access drill']
          }
        }
      ]
    }
    actions: [
      {
        order: 1
        actionType: 'RunPlaybook'
        actionConfiguration: { logicAppResourceId: playbook.id, tenantId: tenant().tenantId }
      }
    ]
  }
  dependsOn: [startPlaybook, startJobs, readRunbook, readIncidents, blobGrants]
}
output ruleId string = automationRule.id
output playbookName string = playbook.name

resource workflowDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: playbook
  name: '${prefix}-workflow'
  properties: {
    workspaceId: workspace.id
    logs: [{ category: 'WorkflowRuntime', enabled: true }]
  }
}
