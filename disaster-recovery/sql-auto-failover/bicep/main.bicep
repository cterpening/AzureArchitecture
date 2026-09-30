@description('Primary Azure region')
param locationPrimary string = 'eastus'
@description('Secondary Azure region')
param locationSecondary string = 'westus2'
param environment string = 'dev'
param workload string = 'sql-dr'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
@secure()
param sqlAdminPassword string

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var primaryServerName = 'sql-${workload}-primary-${environment}'
var secondaryServerName = 'sql-${workload}-secondary-${environment}'
var dbName = 'db-${workload}'
var fogName = 'fog-${workload}-${environment}'
var lawName = 'law-${workload}-${environment}'

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: locationPrimary
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

resource primaryServer 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: primaryServerName
  location: locationPrimary
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
  }
}

resource secondaryServer 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: secondaryServerName
  location: locationSecondary
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
  }
}

resource database 'Microsoft.Sql/servers/databases@2023-08-01-preview' = {
  parent: primaryServer
  name: dbName
  location: locationPrimary
  tags: tags
  sku: {
    name: 'GP_Gen5'
    tier: 'GeneralPurpose'
    capacity: 2
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    licenseType: 'LicenseIncluded'
  }
}

resource fog 'Microsoft.Sql/servers/failoverGroups@2023-08-01-preview' = {
  parent: primaryServer
  name: fogName
  properties: {
    partnerServers: [
      {
        id: secondaryServer.id
      }
    ]
    databases: [
      database.id
    ]
    readWriteEndpoint: {
      failoverPolicy: 'Automatic'
      failoverWithDataLossGracePeriodMinutes: 60
    }
  }
}

resource diagDb 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-db'
  scope: database
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'SQLInsights'
        enabled: true
      }
      {
        category: 'AutomaticTuning'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'Basic'
        enabled: true
      }
    ]
  }
}

output failoverGroupId string = fog.id
output primaryServerFqdn string = primaryServer.properties.fullyQualifiedDomainName
output secondaryServerFqdn string = secondaryServer.properties.fullyQualifiedDomainName
