@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'integration-team@example.com'
@description('Cost center')
param costCenter string = 'CC-INT-003'

var tags = {
  Environment: environment
  Workload: 'notification-hubs'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource nhNamespace 'Microsoft.NotificationHubs/namespaces@2023-01-01-preview' = {
  name: 'nhns-${environment}'
  location: location
  tags: tags
  sku: { name: 'Free' }
  properties: {
    namespaceType: 'NotificationHub'
  }
}

resource notificationHub 'Microsoft.NotificationHubs/namespaces/notificationHubs@2023-01-01-preview' = {
  parent: nhNamespace
  name: 'nh-${environment}'
  location: location
  tags: tags
  properties: {}
}

output notificationHubId string = notificationHub.id
