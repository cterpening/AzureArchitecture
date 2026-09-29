@description('Display name for the B2C tenant')
param displayName string = 'MyB2CTenant'

@description('Domain name for the B2C tenant (must be globally unique .onmicrosoft.com)')
param domainName string = 'myb2ctenant.onmicrosoft.com'

@description('Country code for data residency')
param countryCode string = 'US'

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'entra-b2c'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Confidential'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource b2cTenant 'Microsoft.AzureActiveDirectory/b2cDirectories@2021-04-01' = {
  name: domainName
  location: 'United States'
  tags: tags
  sku: {
    name: 'PremiumP1'
    tier: 'A0'
  }
  properties: {
    createTenantProperties: {
      displayName: displayName
      countryCode: countryCode
    }
  }
}
