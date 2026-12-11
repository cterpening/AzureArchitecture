param hubName string
param consumerGroupName string

resource hub 'Microsoft.Devices/IotHubs@2023-06-30' existing = {
  name: hubName
}

resource consumer 'Microsoft.Devices/IotHubs/eventHubEndpoints/ConsumerGroups@2023-06-30' = {
  name: '${hub.name}/events/${consumerGroupName}'
  properties: {
    name: consumerGroupName
  }
}

output name string = consumerGroupName
output hubId string = hub.id
