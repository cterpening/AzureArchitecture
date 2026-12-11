@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'prod'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DAT-001'

type iotHubSource = {
  @minLength(1)
  hubName: string
  @minLength(1)
  resourceGroupName: string
  @minLength(1)
  policyName: string
}

@description('Existing IoT Hub and service-read policy. The starter creates a consumer group for this cluster.')
param iotSource iotHubSource?

var tags = {
  Environment: environment
  Workload: 'data-explorer'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource kustoCluster 'Microsoft.Kusto/clusters@2023-08-15' = {
  name: 'adx${environment}'
  location: location
  tags: tags
  sku: {
    name: 'Dev(No SLA)_Standard_D11_v2'
    tier: 'Basic'
    capacity: 1
  }
  identity: { type: 'SystemAssigned' }
}

resource kustoDatabase 'Microsoft.Kusto/clusters/databases@2023-08-15' = {
  parent: kustoCluster
  name: 'telemetry-db'
  location: location
  kind: 'ReadWrite'
  properties: {
    hotCachePeriod: 'P7D'
    softDeletePeriod: 'P30D'
  }
}

module iotConsumer 'iot-consumer.bicep' = if (iotSource != null) {
  name: 'adx-cg-${uniqueString(deployment().name, kustoCluster.id)}'
  scope: resourceGroup(iotSource.?resourceGroupName ?? resourceGroup().name)
  params: {
    hubName: iotSource!.hubName
    consumerGroupName: '${kustoCluster.name}-telemetry'
  }
}

resource telemetrySchema 'Microsoft.Kusto/clusters/databases/scripts@2023-08-15' = if (iotSource != null) {
  parent: kustoDatabase
  name: 'device-telemetry-schema'
  properties: {
    // This checked-in KQL contains only the table and mapping definitions.
    #disable-next-line use-secure-value-for-secure-inputs
    scriptContent: loadTextContent('../iot/telemetry.kql')
    forceUpdateTag: uniqueString(loadTextContent('../iot/telemetry.kql'))
    continueOnErrors: false
  }
}

resource telemetryConnection 'Microsoft.Kusto/clusters/databases/dataConnections@2023-08-15' = if (iotSource != null) {
  parent: kustoDatabase
  name: 'device-telemetry'
  location: location
  kind: 'IotHub'
  properties: {
    iotHubResourceId: iotConsumer!.outputs.hubId
    consumerGroup: iotConsumer!.outputs.name
    sharedAccessPolicyName: iotSource!.policyName
    tableName: 'DeviceTelemetry'
    mappingRuleName: 'DeviceTelemetryJson'
    dataFormat: 'MULTIJSON'
    databaseRouting: 'Single'
  }
  dependsOn: [telemetrySchema]
}

output kustoUri string = kustoCluster.properties.uri
