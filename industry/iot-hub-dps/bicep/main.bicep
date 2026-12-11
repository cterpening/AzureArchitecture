// Azure IoT Hub + Device Provisioning Service
// Pattern #157 — industry/iot-hub-dps

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'iotdps'

@description('Owner tag.')
param owner string = 'iot-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

type modelStore = {
  accountName: string
  readerId: string
  publisherId: string
}
@description('Optional model artifact account, edge reader and publisher identities.')
param edgeModels modelStore?

var iothubName = 'iot-${workload}-${environment}'
var dpsName = 'iotdps-${workload}-${environment}'
var workspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

resource iothub 'Microsoft.Devices/IotHubs@2022-04-30-preview' = {
  name: iothubName
  location: location
  tags: tags
  sku: {
    name: 'S1'
    capacity: 1
  }
  properties: {}
}

resource dps 'Microsoft.Devices/provisioningServices@2022-02-05' = {
  name: dpsName
  location: location
  tags: tags
  sku: {
    name: 'S1'
    capacity: 1
  }
  properties: {
    allocationPolicy: 'Hashed'
    iotHubs: [
      {
        connectionString: 'HostName=${iothub.properties.hostName};SharedAccessKeyName=iothubowner;SharedAccessKey=${listKeys(iothub.id, iothub.apiVersion).value[0].primaryKey}'
        location: location
        applyAllocationPolicy: true
      }
    ]
  }
}

module modelStoreResources 'edge-models.bicep' = if (edgeModels != null) {
  name: 'edge-models'
  params: { location: location, tags: tags, settings: edgeModels! }
}

output iothubHostname string = iothub.properties.hostName
output dpsId string = dps.id
