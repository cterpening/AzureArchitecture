@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'web-team@example.com'
@description('Cost center')
param costCenter string = 'CC-WEB-003'

var tags = {
  Environment: environment
  Workload: 'front-door-cdn'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'public'
}

resource afdProfile 'Microsoft.Cdn/profiles@2023-05-01' = {
  name: 'afd-cdn-${environment}'
  location: 'global'
  tags: tags
  sku: {
    name: 'Standard_AzureFrontDoor'
  }
}

resource afdEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2023-05-01' = {
  parent: afdProfile
  name: 'ep-${environment}'
  location: 'global'
  tags: tags
  properties: {
    enabledState: 'Enabled'
  }
}

resource originGroup 'Microsoft.Cdn/profiles/originGroups@2023-05-01' = {
  parent: afdProfile
  name: 'og-main'
  properties: {
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
    }
  }
}

resource origin 'Microsoft.Cdn/profiles/originGroups/origins@2023-05-01' = {
  parent: originGroup
  name: 'origin-main'
  properties: {
    hostName: 'www.example.com'
    httpPort: 80
    httpsPort: 443
    enabledState: 'Enabled'
  }
}

output afdEndpointHostname string = afdEndpoint.properties.hostName
