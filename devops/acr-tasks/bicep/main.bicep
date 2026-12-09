@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'acr-tasks'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

var tags = { Environment: environment, Workload: workload, ManagedBy: 'Bicep', Owner: owner, CostCenter: costCenter, DataClassification: dataClassification }
var acrName = 'acr${replace(workload, '-', '')}${environment}'

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  tags: tags
  sku: { name: 'Standard' }
  identity: { type: 'SystemAssigned' }
  properties: { adminUserEnabled: false }
}

resource acrTask 'Microsoft.ContainerRegistry/registries/tasks@2019-06-01-preview' = {
  parent: acr
  name: 'task-build-image'
  location: location
  properties: {
    platform: { os: 'Linux' }
    step: {
      type: 'Docker'
      dockerFilePath: 'hello-world.dockerfile'
      contextPath: 'https://github.com/Azure-Samples/acr-tasks.git'
      imageNames: ['myapp:{{.Run.ID}}']
    }
    trigger: {
      timerTriggers: [
        {
          name: 'daily-build'
          schedule: '0 2 * * *'
        }
      ]
    }
  }
}
