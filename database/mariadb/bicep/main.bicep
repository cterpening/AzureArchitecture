@description('Azure region.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name.')
param workload string = 'mariadb'

@description('Owner tag.')
param owner string = 'db-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Admin username.')
param adminUsername string = 'dbadmin'

@description('Admin password.')
@secure()
param adminPassword string

@description('SKU name.')
param skuName string = 'B_Gen5_1'

@description('Storage in MB.')
param storageMb int = 5120

@description('MariaDB version.')
param mariadbVersion string = '10.3'

var serverName = 'maria-${workload}-${environment}'
var databaseName = 'db-${workload}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource mariadbServer 'Microsoft.DBforMariaDB/servers@2018-06-01' = {
  name: serverName
  location: location
  tags: tags
  sku: {
    name: skuName
    tier: 'Basic'
    capacity: 1
    family: 'Gen5'
    size: string(storageMb)
  }
  properties: {
    administratorLogin: adminUsername
    administratorLoginPassword: adminPassword
    createMode: 'Default'
    version: mariadbVersion
    sslEnforcement: 'Enabled'
    minimalTlsVersion: 'TLS1_2'
    publicNetworkAccess: 'Disabled'
    storageProfile: {
      storageMB: storageMb
      backupRetentionDays: 7
      geoRedundantBackup: 'Disabled'
      storageAutogrow: 'Enabled'
    }
  }
}

resource database 'Microsoft.DBforMariaDB/servers/databases@2018-06-01' = {
  parent: mariadbServer
  name: databaseName
  properties: {
    charset: 'utf8'
    collation: 'utf8_general_ci'
  }
}

output serverName string = mariadbServer.name
output serverFqdn string = mariadbServer.properties.fullyQualifiedDomainName
output databaseName string = database.name
