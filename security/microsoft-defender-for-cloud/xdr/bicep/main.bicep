param workspaceName string
@allowed(['defender-portal', 'azure-portal'])
param portal string = 'defender-portal'
@description('Set to true only when this workspace owns the manual XDR connector.')
param installXdr bool = false
@description('Set to true for a separately approved subscription Defender for Cloud connector.')
param installCloud bool = false
param cloudSubscriptionId string = subscription().subscriptionId
param analystGroupId string

resource workspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' existing = { name: workspaceName }
var rowsQuery = replace(
  loadTextContent('../membership.kql'),
  'let incidentId = \'__INCIDENT__\';',
  'let incidentId = CaseNumber;'
)
var manual = installXdr && portal == 'defender-portal'
  ? fail('The Defender portal manages its XDR connector.')
  : installXdr
resource xdr 'Microsoft.SecurityInsights/dataConnectors@2025-10-01-preview' = if (manual) {
  scope: workspace
  name: guid(workspace.id, tenant().tenantId, 'xdr-incidents')
  kind: 'MicrosoftThreatProtection'
  properties: {
    tenantId: tenant().tenantId
    dataTypes: { incidents: { state: 'Enabled' } }
  }
}
resource cloud 'Microsoft.SecurityInsights/dataConnectors@2024-03-01' = if (installCloud) {
  scope: workspace
  name: guid(workspace.id, cloudSubscriptionId, 'cloud-alerts')
  kind: 'AzureSecurityCenter'
  properties: {
    subscriptionId: cloudSubscriptionId
    dataTypes: { alerts: { state: 'Enabled' } }
  }
}
resource membership 'Microsoft.OperationalInsights/workspaces/savedSearches@2020-08-01' = {
  parent: workspace
  name: 'xdr-case-membership'
  properties: {
    category: 'Defender XDR'
    displayName: 'Case membership by provider incident ID'
    functionAlias: 'XdrCaseMembership'
    functionParameters: 'CaseNumber:string'
    query: rowsQuery
    version: 2
  }
}
resource analyst 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: workspace
  name: guid(workspace.id, analystGroupId, 'Log Analytics Reader')
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '73c42c96-874c-492b-b04d-ab87d138a893'
    )
    principalId: analystGroupId
    principalType: 'Group'
  }
}
output savedFunction string = membership.name
