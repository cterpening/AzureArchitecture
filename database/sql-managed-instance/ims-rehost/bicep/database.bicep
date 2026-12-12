param managedInstanceName string
@description('Fresh disposable database, also passed to IMSql.DbGenerator as DbName.')
@minLength(9)
@maxLength(32)
param databaseName string
param location string = resourceGroup().location

resource instance 'Microsoft.Sql/managedInstances@2023-08-01' existing = { name: managedInstanceName }
resource pilot 'Microsoft.Sql/managedInstances/databases@2023-08-01' = {
  parent: instance
  name: startsWith(databaseName, 'IMSPilot') ? databaseName : fail('Choose an IMSPilot-prefixed pilot database.')
  location: location
  properties: {}
}
output databaseId string = pilot.id
