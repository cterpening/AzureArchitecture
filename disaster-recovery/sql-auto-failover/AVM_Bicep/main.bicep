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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

// The module writes the Default SQL connection policy and a TLS 1.2 minimum when omitted. Set connectionPolicy to its deployed value when adopting a server with a custom policy. Existing administrator principals and native auditing follow the original.
module primaryServerAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, primaryServerName, 'primaryServer')}'
  params: {
    auditSettings: {}
    name: primaryServerName
    location: locationPrimary
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    administratorLogin: 'sqladmin'
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    enableTelemetry: enableAvmTelemetry
  }
}

resource primaryServer 'Microsoft.Sql/servers@2023-08-01-preview' existing = {
  name: primaryServerName
}

module secondaryServerAvm 'br/public:avm/res/sql/server:0.23.2' = {
  name: 'avm-${uniqueString(deployment().name, secondaryServerName, 'secondaryServer')}'
  params: {
    auditSettings: {}
    name: secondaryServerName
    location: locationSecondary
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    administratorLogin: 'sqladmin'
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
    enableTelemetry: enableAvmTelemetry
  }
}

resource secondaryServer 'Microsoft.Sql/servers@2023-08-01-preview' existing = {
  name: secondaryServerName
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
  dependsOn: [
    primaryServerAvm
  ]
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
  dependsOn: [
    primaryServerAvm
    secondaryServerAvm
  ]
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
