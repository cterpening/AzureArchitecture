targetScope = 'subscription'
param machineId string
param machineName string
resource definition 'Microsoft.Authorization/policyDefinitions@2023-04-01' = {
  name: 'audit-arc-sql-${uniqueString(toLower(machineId))}'
  properties: {
    displayName: 'Audit the SQL Server extension on ${machineName}'
    policyType: 'Custom'
    mode: 'All'
    policyRule: loadJsonContent('../management/audit-extension.json')
  }
}
output id string = definition.id
