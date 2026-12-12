param hsmName string
param workspaceId string
resource hsm 'Microsoft.KeyVault/managedHSMs@2024-11-01' existing = { name: hsmName }
resource audit 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: hsm
  name: 'sql-tde-audit'
  properties: { workspaceId: workspaceId, logs: [{ category: 'AuditEvent', enabled: true }] }
}
