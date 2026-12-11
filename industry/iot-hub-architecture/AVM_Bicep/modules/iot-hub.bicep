param name string
param dpsName string
param location string

@allowed(['F1', 'B1', 'B2', 'B3', 'S1', 'S2', 'S3'])
param sku string = 'S1'

param capacity int = 1

@secure()
param eventHubConnectionString string

@secure()
param storageConnectionString string

param uploadContainerName string
param privateUpload object = {}
param logAnalyticsWorkspaceId string
param tags object = {}

// The starter keeps SAS authentication for devices, modules and IoT Hub services. When omitted, the module selects TLS 1.2, the public endpoint and unrestricted outbound connectivity.
@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

module iotHubAvm 'br/public:avm/res/devices/iot-hub:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, name, 'iotHub')}'
  params: {
    managedIdentities: empty(privateUpload) ? {} : { systemAssigned: true }
    disableDeviceSAS: false
    disableLocalAuth: false
    disableModuleSAS: false
    restrictOutboundNetworkAccess: false
    publicNetworkAccess: 'Enabled'
    name: name
    location: location
    tags: tags
    skuCapacity: capacity
    skuName: sku
    routing: {
      endpoints: {
        eventHubs: [
          {
            name: 'events-telemetry'
            connectionString: eventHubConnectionString
            authenticationType: 'keyBased'
          }
        ]
      }
      routes: [
        {
          name: 'telemetry-to-eventhub'
          source: 'DeviceMessages'
          condition: 'true'
          endpointNames: ['events-telemetry']
          isEnabled: true
        }
        {
          name: 'twin-changes'
          source: 'TwinChangeEvents'
          condition: 'true'
          endpointNames: ['events-telemetry']
          isEnabled: true
        }
      ]
      fallbackRoute: {
        name: '$fallback'
        source: 'DeviceMessages'
        condition: 'true'
        endpointNames: ['events']
        isEnabled: true
      }
    }
    storageEndpoints: {
      '$default': {
        ...((privateUpload.?activate ?? false) ? { authenticationType: 'identityBased' } : {})
        sasTtlAsIso8601: (privateUpload.?activate ?? false) ? 'PT15M' : 'PT1H'
        connectionString: (privateUpload.?activate ?? false) ? 'DefaultEndpointsProtocol=https;AccountName=${privateUpload.storageName};AccountKey=${listKeys(resourceId('Microsoft.Storage/storageAccounts', privateUpload.storageName), '2023-05-01').keys[0].value};EndpointSuffix=${az.environment().suffixes.storage}' : storageConnectionString
        containerName: (privateUpload.?activate ?? false) ? 'uploads' : uploadContainerName
      }
    }
    messagingEndpoints: {
      fileNotifications: {
        lockDurationAsIso8601: 'PT1M'
        ttlAsIso8601: 'PT1H'
        maxDeliveryCount: 10
      }
    }
    enableFileUploadNotifications: true
    cloudToDevice: {
      maxDeliveryCount: 10
      defaultTtlAsIso8601: 'PT1H'
      feedback: {
        lockDurationAsIso8601: 'PT60S'
        ttlAsIso8601: 'PT1H'
        maxDeliveryCount: 10
      }
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource iotHub 'Microsoft.Devices/IotHubs@2023-06-30' existing = {
  name: name
}

resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${name}'
  scope: iotHub
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      {
        category: 'Connections'
        enabled: true
      }
      {
        category: 'DeviceTelemetry'
        enabled: true
      }
      {
        category: 'C2DCommands'
        enabled: true
      }
      {
        category: 'DeviceIdentityOperations'
        enabled: true
      }
      {
        category: 'FileUploadOperations'
        enabled: true
      }
      {
        category: 'Routes'
        enabled: true
      }
      {
        category: 'D2CTwinOperations'
        enabled: true
      }
      {
        category: 'C2DTwinOperations'
        enabled: true
      }
      {
        category: 'TwinQueries'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    iotHubAvm
  ]
}

resource dps 'Microsoft.Devices/provisioningServices@2022-02-05' = {
  name: dpsName
  location: location
  sku: {
    name: 'S1'
    capacity: 1
  }
  properties: {
    allocationPolicy: 'Hashed'
    iotHubs: [
      {
        connectionString: 'HostName=${iotHub.properties.hostName};SharedAccessKeyName=iothubowner;SharedAccessKey=${iotHub.listKeys().value[0].primaryKey}'
        location: location
        allocationWeight: 100
        applyAllocationPolicy: true
      }
    ]
  }
  tags: tags
  dependsOn: [
    iotHubAvm
  ]
}

output name string = iotHub.name
output hostname string = iotHub.properties.hostName
output principalId string = empty(privateUpload) ? '' : iotHub.identity.principalId
output dpsName string = dps.name
output dpsIdScope string = dps.properties.idScope

@secure()
output primaryKey string = iotHub.listKeys().value[0].primaryKey
