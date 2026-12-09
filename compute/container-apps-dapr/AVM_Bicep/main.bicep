targetScope = 'resourceGroup'

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------
@description('Azure region')
param location string = 'eastus2'

@description('Environment name')
param environment string = 'prod'

@description('Workload name')
param workload string = 'aca-dapr'

@description('Owner email')
param owner string = 'platform-team@example.com'

@description('Cost center')
param costCenter string = 'CC-APP-003'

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
var prefix = 'aca-dapr-${environment}'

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
    retentionInDays: 30
  }
}

// ---------------------------------------------------------------------------
// Container Apps Environment
// ---------------------------------------------------------------------------
// The Container Apps environment module uses ME_<environment-name> for the infrastructure resource group, truncated to 63 characters, when the original lets Azure choose this name. It preserves public access, zone redundancy, and peer traffic encryption from the original configuration.
module acaEnvironmentAvm 'br/public:avm/res/app/managed-environment:0.17.1' = {
  name: 'avm-${uniqueString(deployment().name, 'cae-${prefix}', 'acaEnvironment')}'
  params: {
    publicNetworkAccess: 'Enabled'
    zoneRedundant: false
    peerTrafficEncryption: false
    appLogsConfiguration: { destination: 'log-analytics', logAnalyticsWorkspaceResourceId: logAnalytics.id }
    name: 'cae-${prefix}'
    location: location
    tags: tags
    enableTelemetry: enableAvmTelemetry
  }
}

resource acaEnvironment 'Microsoft.App/managedEnvironments@2023-05-01' existing = {
  name: 'cae-${prefix}'
}

// ---------------------------------------------------------------------------
// Service Bus Namespace (Dapr pub/sub)
// ---------------------------------------------------------------------------
resource serviceBusNamespace 'Microsoft.ServiceBus/namespaces@2022-10-01-preview' = {
  name: 'sb-${prefix}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
}

resource ordersTopics 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  name: 'orders'
  parent: serviceBusNamespace
  properties: {
    defaultMessageTimeToLive: 'P1D'
  }
}

resource processorSubscription 'Microsoft.ServiceBus/namespaces/topics/subscriptions@2022-10-01-preview' = {
  name: 'processor-sub'
  parent: ordersTopics
  properties: {
    maxDeliveryCount: 3
  }
}

// ---------------------------------------------------------------------------
// Container Registry
// ---------------------------------------------------------------------------
resource acr 'Microsoft.ContainerRegistry/registries@2023-01-01-preview' = {
  name: 'acr${replace(prefix, '-', '')}'
  location: location
  tags: tags
  sku: {
    name: 'Basic'
  }
  properties: {
    adminUserEnabled: false
  }
}

// ---------------------------------------------------------------------------
// User-Assigned Managed Identity
// ---------------------------------------------------------------------------
resource acaIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${prefix}-aca'
  location: location
  tags: tags
}

// ---------------------------------------------------------------------------
// Dapr Component: Service Bus pub/sub
// ---------------------------------------------------------------------------
resource daprPubSub 'Microsoft.App/managedEnvironments/daprComponents@2023-05-01' = {
  name: 'pubsub'
  parent: acaEnvironment
  properties: {
    componentType: 'pubsub.azure.servicebus.topics'
    version: 'v1'
    ignoreErrors: false
    metadata: [
      {
        name: 'namespaceName'
        value: '${serviceBusNamespace.name}.servicebus.windows.net'
      }
      {
        name: 'azureClientId'
        value: acaIdentity.properties.clientId
      }
    ]
  }
  dependsOn: [
    acaEnvironmentAvm
  ]
}

// ---------------------------------------------------------------------------
// Order Processor Container App
// ---------------------------------------------------------------------------
resource orderProcessor 'Microsoft.App/containerApps@2023-05-01' = {
  name: 'ca-order-processor'
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${acaIdentity.id}': {}
    }
  }
  properties: {
    managedEnvironmentId: acaEnvironment.id
    configuration: {
      dapr: {
        enabled: true
        appId: 'order-processor'
        appPort: 5001
        appProtocol: 'http'
      }
    }
    template: {
      containers: [
        {
          name: 'order-processor'
          image: 'mcr.microsoft.com/azuredocs/containerapps-helloworld:latest'
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
        }
      ]
      scale: {
        minReplicas: 1
        maxReplicas: 5
      }
    }
  }
  dependsOn: [
    acaEnvironmentAvm
  ]
}

// ---------------------------------------------------------------------------
// Order Publisher Container App
// ---------------------------------------------------------------------------
resource orderPublisher 'Microsoft.App/containerApps@2023-05-01' = {
  name: 'ca-order-publisher'
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${acaIdentity.id}': {}
    }
  }
  properties: {
    managedEnvironmentId: acaEnvironment.id
    configuration: {
      dapr: {
        enabled: true
        appId: 'order-publisher'
        appPort: 5002
        appProtocol: 'http'
      }
    }
    template: {
      containers: [
        {
          name: 'order-publisher'
          image: 'mcr.microsoft.com/azuredocs/containerapps-helloworld:latest'
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
        }
      ]
      scale: {
        minReplicas: 1
        maxReplicas: 3
      }
    }
  }
  dependsOn: [
    acaEnvironmentAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------
output acaEnvironmentId string = acaEnvironment.id
output orderProcessorFqdn string = orderProcessor.properties.latestRevisionFqdn
output orderPublisherFqdn string = orderPublisher.properties.latestRevisionFqdn
output serviceBusNamespaceId string = serviceBusNamespace.id
