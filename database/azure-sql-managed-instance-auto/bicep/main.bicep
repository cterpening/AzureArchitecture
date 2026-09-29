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
param adminPassword string = 'P@ssw0rd1234!'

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

resource sqlMI 'Microsoft.Sql/managedInstances@2022-05-01-preview' = {
  name: 'sqlmi-primary-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'GP_Gen5'
    tier: 'GeneralPurpose'
    family: 'Gen5'
    capacity: 4
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: adminPassword
    subnetId: vnet.properties.subnets[0].id
    storageSizeInGB: 32
    vCores: 4
    licenseType: 'BasePrice'
  }
}

output sqlMiFqdn string = sqlMI.properties.fullyQualifiedDomainName
