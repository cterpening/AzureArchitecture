@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'app-team@example.com'
@description('Cost center')
param costCenter string = 'CC-APP-001'

var tags = {
  Environment: environment
  Workload: 'spring-apps'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource springService 'Microsoft.AppPlatform/Spring@2023-12-01' = {
  name: 'spring-${environment}'
  location: location
  tags: tags
  sku: {
    name: 'B0'
    tier: 'Basic'
  }
  properties: {}
}

output springServiceId string = springService.id
