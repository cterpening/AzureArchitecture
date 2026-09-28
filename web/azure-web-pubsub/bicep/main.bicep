@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'webpubsub'

@description('Owner tag value.')
param owner string = 'app-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Web PubSub SKU.')
@allowed(['Free_F1', 'Standard_S1'])
param sku string = 'Free_F1'

@description('Number of units.')
param capacity int = 1

var serviceName = 'wps-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource webPubSub 'Microsoft.SignalRService/webPubSub@2023-02-01' = {
  name: serviceName
  location: location
  tags: tags
  sku: {
    name: sku
    capacity: capacity
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: 'Enabled'
    tls: {
      clientCertEnabled: false
    }
  }
}

resource defaultHub 'Microsoft.SignalRService/webPubSub/hubs@2023-02-01' = {
  parent: webPubSub
  name: 'default'
  properties: {
    anonymousConnectPolicy: 'deny'
    eventHandlers: [
      {
        urlTemplate: 'https://placeholder.azurewebsites.net/api/webpubsub'
        userEventPattern: '*'
        systemEvents: [
          'connect'
          'connected'
          'disconnected'
        ]
      }
    ]
  }
}

output webPubSubName string = webPubSub.name
output webPubSubHostname string = webPubSub.properties.hostName
output webPubSubId string = webPubSub.id
output systemIdentityPrincipalId string = webPubSub.identity.principalId
