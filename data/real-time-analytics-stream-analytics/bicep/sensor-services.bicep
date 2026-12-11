param cosmosAccountName string
param postgresServerName string
param workloadPrincipalId string

resource account 'Microsoft.DocumentDB/databaseAccounts@2024-05-15' existing = { name: cosmosAccountName }
resource db 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2024-05-15' = {
  parent: account
  name: 'sensorstream'
  properties: { resource: { id: 'sensorstream' } }
}
resource readings 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2024-05-15' = {
  parent: db
  name: 'readings'
  properties: { resource: { id: 'readings', partitionKey: { paths: ['/sensorId'], kind: 'Hash', version: 2 } } }
}
var roleId = '${account.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002'
resource access 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-05-15' = {
  parent: account
  name: guid(readings.id, workloadPrincipalId, roleId)
  properties: {
    scope: '${account.id}/dbs/${db.name}/colls/${readings.name}'
    principalId: workloadPrincipalId
    roleDefinitionId: roleId
  }
}
resource pg 'Microsoft.DBforPostgreSQL/flexibleServers@2024-08-01' existing = { name: postgresServerName }
resource results 'Microsoft.DBforPostgreSQL/flexibleServers/databases@2024-08-01' = {
  parent: pg
  name: 'sensorstream'
  properties: { charset: 'UTF8', collation: 'en_US.utf8' }
}
