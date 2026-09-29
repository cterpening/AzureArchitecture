// Azure Orbital Ground Station
// Pattern #156 — industry/azure-orbital

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'orbital'

@description('Owner tag.')
param owner string = 'space-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('NORAD catalog ID.')
param noradId string = '25544'

@description('Spacecraft display name.')
param spacecraftDisplayName string = 'ISS'

var spacecraftName = 'sc-${spacecraftDisplayName}-${environment}'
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

resource spacecraft 'Microsoft.Orbital/spacecrafts@2022-11-01' = {
  name: spacecraftName
  location: location
  tags: tags
  properties: {
    noradId: noradId
    titleLine: '${spacecraftDisplayName} (ZARYA)'
    tleLines: [
      '1 25544U 98067A   21156.30527927  .00003432  00000-0  70541-4 0  9993'
      '2 25544  51.6445 213.7621 0003475  90.8339 270.1338 15.48930856285869'
    ]
    links: [
      {
        name: 'Downlink-S-Band'
        direction: 'Downlink'
        polarization: 'RHCP'
        bandwidthMHz: 1
        centerFrequencyMHz: 2250
      }
    ]
  }
}

output spacecraftId string = spacecraft.id
