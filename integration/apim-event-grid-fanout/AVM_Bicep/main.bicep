@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'apim-eg-fanout'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@description('Optional HTTPS endpoint for the first handler. Omit to skip this subscription.')
@secure()
param handler1WebhookUrl string = ''

@description('Optional HTTPS endpoint for the second handler. Omit to skip this subscription.')
@secure()
param handler2WebhookUrl string = ''

func authority(url string) string => first(split(first(split(skip(url, 8), '/')), '?'))

func validWebhookUrl(url string) bool =>
  !contains(
    [
      startsWith(toLower(url), 'https://')
      !empty(authority(url))
      !contains(authority(url), '@')
      !contains(url, '#')
      !contains(url, ' ')
      !contains(url, '\t')
      !contains(url, '\r')
      !contains(url, '\n')
    ],
    false
  )

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var apimName = 'apim-${workload}-${environment}'
var egtName = 'egt-${workload}-${environment}'

resource apim 'Microsoft.ApiManagement/service@2023-05-01-preview' = {
  name: apimName
  location: location
  tags: tags
  sku: {
    name: 'Developer'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherName: 'Platform Team'
    publisherEmail: 'platform@example.com'
  }
}

// The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.
module eventGridTopicAvm 'br/public:avm/res/event-grid/topic:0.10.0' = {
  name: 'avm-${uniqueString(deployment().name, egtName, 'eventGridTopic')}'
  params: {
    name: egtName
    location: location
    tags: tags
    managedIdentities: {
      systemAssigned: true
    }
    disableLocalAuth: false
    minimumTlsVersionAllowed: '1.2'
    inputSchema: 'EventGridSchema'
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventGridTopic 'Microsoft.EventGrid/topics@2022-06-15' existing = {
  name: egtName
}

resource sub1 'Microsoft.EventGrid/topics/eventSubscriptions@2022-06-15' = if (!empty(handler1WebhookUrl)) {
  parent: eventGridTopic
  name: 'sub-handler-1-${environment}'
  properties: {
    eventDeliverySchema: 'EventGridSchema'
    destination: {
      endpointType: 'WebHook'
      properties: {
        endpointUrl: validWebhookUrl(handler1WebhookUrl)
          ? handler1WebhookUrl
          : fail('Supply a complete HTTPS webhook URL without user information, whitespace or a fragment.')
      }
    }
  }
  dependsOn: [
    eventGridTopicAvm
  ]
}

resource sub2 'Microsoft.EventGrid/topics/eventSubscriptions@2022-06-15' = if (!empty(handler2WebhookUrl)) {
  parent: eventGridTopic
  name: 'sub-handler-2-${environment}'
  properties: {
    eventDeliverySchema: 'EventGridSchema'
    destination: {
      endpointType: 'WebHook'
      properties: {
        endpointUrl: validWebhookUrl(handler2WebhookUrl)
          ? handler2WebhookUrl
          : fail('Supply a complete HTTPS webhook URL without user information, whitespace or a fragment.')
      }
    }
  }
  dependsOn: [
    eventGridTopicAvm
  ]
}
