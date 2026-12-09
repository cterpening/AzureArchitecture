@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'db-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DB-001'
@secure()
@description('Admin password')
param adminPassword string

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'sql-mi-auto'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'confidential'
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: 'vnet-sqlmi-${environment}'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.20.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-mi'
        properties: {
          addressPrefix: '10.20.1.0/24'
          delegations: [
            {
              name: 'mi-delegation'
              properties: {
                serviceName: 'Microsoft.Sql/managedInstances'
              }
            }
          ]
        }
      }
    ]
  }
}

// The instance uses the service-default connection policy, UTC, TLS 1.2 and geo-redundant backup storage where the original leaves them implicit. The module sends an Entra administrator type without adding an administrator identity.
module sqlMIAvm 'br/public:avm/res/sql/managed-instance:0.5.1' = {
  name: 'avm-${uniqueString(deployment().name, 'sqlmi-primary-${environment}', 'sqlMI')}'
  params: {
    subnetResourceId: vnet.properties.subnets[0].id
    name: 'sqlmi-primary-${environment}'
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    skuName: 'GP_Gen5'
    proxyOverride: 'Default'
    skuTier: 'GeneralPurpose'
    hardwareFamily: 'Gen5'
    vCores: 4
    administratorLogin: 'sqladmin'
    administratorLoginPassword: adminPassword
    storageSizeInGB: 32
    licenseType: 'BasePrice'
    enableTelemetry: enableAvmTelemetry
  }
}

resource sqlMI 'Microsoft.Sql/managedInstances@2022-05-01-preview' existing = {
  name: 'sqlmi-primary-${environment}'
}

output sqlMiFqdn string = sqlMI.properties.fullyQualifiedDomainName
