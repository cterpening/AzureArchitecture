targetScope = 'resourceGroup'

param enableWebPubSub bool
param webPubSubName string
param enableApiManagement bool
param apimName string
param apimPublisherEmail string
param apimPublisherName string
param apimSkuName string
param enableFrontDoor bool
param frontDoorName string
param storagePrimaryBlobHost string
param logAnalyticsWorkspaceId string
param location string
param tags object

// ---------------------------------------------------------------------------
// Web PubSub (optional)
// ---------------------------------------------------------------------------

resource webPubSub 'Microsoft.SignalRService/webPubSub@2023-02-01' = if (enableWebPubSub) {
  name: webPubSubName
  location: location
  tags: tags
  sku: {
    name: 'Standard_S1'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    disableAadAuth: false
    disableLocalAuth: true
    publicNetworkAccess: 'Enabled'
  }
}

resource webPubSubHub 'Microsoft.SignalRService/webPubSub/hubs@2023-02-01' = if (enableWebPubSub) {
  parent: webPubSub
  name: 'game-events'
  properties: {
    anonymousConnectPolicy: 'deny'
    eventHandlers: [
      {
        urlTemplate: 'https://game-server-placeholder/connect'
        userEventPattern: 'connect'
      }
      {
        urlTemplate: 'https://game-server-placeholder/events'
        userEventPattern: '*'
      }
    ]
  }
}

// ---------------------------------------------------------------------------
// API Management (optional)
// ---------------------------------------------------------------------------

resource apim 'Microsoft.ApiManagement/service@2023-05-01-preview' = if (enableApiManagement) {
  name: apimName
  location: location
  tags: tags
  sku: {
    name: apimSkuName
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherEmail: apimPublisherEmail
    publisherName: apimPublisherName
  }
}

resource gameApi 'Microsoft.ApiManagement/service/apis@2023-05-01-preview' = if (enableApiManagement) {
  parent: apim
  name: 'game-api'
  properties: {
    displayName: 'Game API'
    path: 'game'
    protocols: ['https']
    serviceUrl: 'https://game-backend-placeholder'
    subscriptionRequired: true
    apiRevision: '1'
  }
}

resource playerApi 'Microsoft.ApiManagement/service/apis@2023-05-01-preview' = if (enableApiManagement) {
  parent: apim
  name: 'player-api'
  properties: {
    displayName: 'Player API'
    path: 'player'
    protocols: ['https']
    serviceUrl: 'https://player-backend-placeholder'
    subscriptionRequired: true
    apiRevision: '1'
  }
}

resource gameApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2023-05-01-preview' = if (enableApiManagement) {
  parent: gameApi
  name: 'policy'
  properties: {
    value: '''
<policies>
  <inbound>
    <rate-limit-by-key calls="100" renewal-period="60"
      counter-key="@(context.Subscription.Id)" />
    <cors allow-credentials="false">
      <allowed-origins><origin>*</origin></allowed-origins>
      <allowed-methods>
        <method>GET</method><method>POST</method>
        <method>PUT</method><method>DELETE</method>
      </allowed-methods>
      <allowed-headers><header>*</header></allowed-headers>
    </cors>
    <base />
  </inbound>
  <backend><base /></backend>
  <outbound><base /></outbound>
  <on-error><base /></on-error>
</policies>'''
    format: 'xml'
  }
}

resource apimDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (enableApiManagement) {
  name: 'diag-apim'
  scope: apim
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { category: 'GatewayLogs', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// ---------------------------------------------------------------------------
// Front Door (optional)
// ---------------------------------------------------------------------------

resource frontDoorProfile 'Microsoft.Cdn/profiles@2023-05-01' = if (enableFrontDoor) {
  name: frontDoorName
  location: 'global'
  tags: tags
  sku: {
    name: 'Standard_AzureFrontDoor'
  }
}

resource frontDoorEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2023-05-01' = if (enableFrontDoor) {
  parent: frontDoorProfile
  name: 'ep-assets'
  location: 'global'
  properties: {
    enabledState: 'Enabled'
  }
}

resource originGroup 'Microsoft.Cdn/profiles/originGroups@2023-05-01' = if (enableFrontDoor) {
  parent: frontDoorProfile
  name: 'og-game-assets'
  properties: {
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
      additionalLatencyInMilliseconds: 50
    }
    healthProbeSettings: {
      probePath: '/health'
      probeRequestType: 'HEAD'
      probeProtocol: 'Https'
      probeIntervalInSeconds: 30
    }
    sessionAffinityState: 'Disabled'
  }
}

resource storageOrigin 'Microsoft.Cdn/profiles/originGroups/origins@2023-05-01' = if (enableFrontDoor) {
  parent: originGroup
  name: 'origin-storage'
  properties: {
    hostName: storagePrimaryBlobHost
    originHostHeader: storagePrimaryBlobHost
    priority: 1
    weight: 1000
    httpPort: 80
    httpsPort: 443
    enabledState: 'Enabled'
    enforceCertificateNameCheck: true
  }
}

resource frontDoorRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2023-05-01' = if (enableFrontDoor) {
  parent: frontDoorEndpoint
  name: 'route-game-assets'
  properties: {
    originGroup: { id: originGroup.id }
    supportedProtocols: ['Http', 'Https']
    patternsToMatch: ['/*']
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    enabledState: 'Enabled'
    cacheConfiguration: {
      queryStringCachingBehavior: 'IgnoreQueryString'
      compressionSettings: {
        isCompressionEnabled: true
        contentTypesToCompress: [
          'application/json'
          'application/xml'
          'text/css'
          'text/html'
          'text/javascript'
          'text/plain'
          'image/svg+xml'
        ]
      }
    }
  }
  dependsOn: [storageOrigin]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output webPubSubHostname string = enableWebPubSub ? webPubSub.properties.hostName : ''
output apimGatewayUrl string = enableApiManagement ? apim.properties.gatewayUrl : ''
output frontDoorEndpointHostname string = enableFrontDoor ? frontDoorEndpoint.properties.hostName : ''
