@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DATA-001'

var tags = {
  Environment: environment
  Workload: 'streamanalytics'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource streamAnalyticsJob 'Microsoft.StreamAnalytics/streamingjobs@2021-10-01-preview' = {
  name: 'asa-${environment}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'Standard'
    }
    compatibilityLevel: '1.2'
    dataLocale: 'en-US'
    eventsOutOfOrderPolicy: 'Adjust'
    outputErrorPolicy: 'Stop'
    eventsOutOfOrderMaxDelayInSeconds: 50
    streamingUnits: 3
    transformation: {
      name: 'transformation'
      properties: {
        streamingUnits: 3
        query: 'SELECT * INTO [output] FROM [input]'
      }
    }
  }
}

output streamAnalyticsJobId string = streamAnalyticsJob.id
