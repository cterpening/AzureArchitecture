targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'event-grid-mqtt'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center code')
param costCenter string = 'CC-IOT-001'

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var prefix = 'eg-mqtt-${environment}'

// ---------------------------------------------------------------------------
// Event Grid Namespace (MQTT broker)
// ---------------------------------------------------------------------------
resource eventGridNamespace 'Microsoft.EventGrid/namespaces@2023-12-15-preview' = {
  name: 'evgns-${prefix}'
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    topicSpacesConfiguration: {
      state: 'Enabled'
      maximumSessionExpiryInHours: 24
      maximumClientSessionsPerAuthenticationName: 5
    }
  }
}

// ---------------------------------------------------------------------------
// Client Group
// ---------------------------------------------------------------------------
resource clientGroup 'Microsoft.EventGrid/namespaces/clientGroups@2023-12-15-preview' = {
  name: 'cg-devices'
  parent: eventGridNamespace
  properties: {
    description: 'IoT device client group'
    query: 'attributes.type IN [\'sensor\', \'gateway\', \'actuator\']'
  }
}

// ---------------------------------------------------------------------------
// Topic Spaces
// ---------------------------------------------------------------------------
resource topicSpacePublish 'Microsoft.EventGrid/namespaces/topicSpaces@2023-12-15-preview' = {
  name: 'ts-device-publish'
  parent: eventGridNamespace
  properties: {
    description: 'Device telemetry publishing topic space'
    topicTemplates: [
      'devices/+/telemetry/#'
    ]
  }
}

resource topicSpaceSubscribe 'Microsoft.EventGrid/namespaces/topicSpaces@2023-12-15-preview' = {
  name: 'ts-device-subscribe'
  parent: eventGridNamespace
  properties: {
    description: 'Device command subscription topic space'
    topicTemplates: [
      'devices/+/commands/#'
    ]
  }
}

// ---------------------------------------------------------------------------
// Permission Bindings
// ---------------------------------------------------------------------------
resource publishBinding 'Microsoft.EventGrid/namespaces/permissionBindings@2023-12-15-preview' = {
  name: 'pb-devices-publish'
  parent: eventGridNamespace
  properties: {
    clientGroupName: clientGroup.name
    topicSpaceName: topicSpacePublish.name
    permission: 'Publisher'
  }
}

resource subscribeBinding 'Microsoft.EventGrid/namespaces/permissionBindings@2023-12-15-preview' = {
  name: 'pb-devices-subscribe'
  parent: eventGridNamespace
  properties: {
    clientGroupName: clientGroup.name
    topicSpaceName: topicSpaceSubscribe.name
    permission: 'Subscriber'
  }
}

// ---------------------------------------------------------------------------
// Event Hubs Namespace
// ---------------------------------------------------------------------------
// For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.
module eventHubNamespaceAvm 'br/public:avm/res/event-hub/namespace:0.15.3' = {
  name: 'avm-${uniqueString(deployment().name, 'evhns-${prefix}', 'eventHubNamespace')}'
  params: {
    name: 'evhns-${prefix}'
    location: location
    tags: tags
    skuCapacity: 1
    skuName: 'Standard'
    disableLocalAuth: false
    authorizationRules: []
    publicNetworkAccess: 'Enabled'
    kafkaEnabled: true
    enableTelemetry: enableAvmTelemetry
  }
}

resource eventHubNamespace 'Microsoft.EventHub/namespaces@2022-10-01-preview' existing = {
  name: 'evhns-${prefix}'
}

resource eventHub 'Microsoft.EventHub/namespaces/eventhubs@2022-10-01-preview' = {
  name: 'evh-telemetry'
  parent: eventHubNamespace
  properties: {
    partitionCount: 4
    messageRetentionInDays: 1
  }
  dependsOn: [
    eventHubNamespaceAvm
  ]
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace
// ---------------------------------------------------------------------------
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'law-${prefix}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output eventGridNamespaceId string = eventGridNamespace.id
output eventHubNamespaceId string = eventHubNamespace.id
output logAnalyticsId string = logAnalytics.id
