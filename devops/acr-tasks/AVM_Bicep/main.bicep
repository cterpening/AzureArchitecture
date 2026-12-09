@description('Azure region for all resources')
param location string = resourceGroup().location
param environment string = 'dev'
param workload string = 'acr-tasks'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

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

module buildTask 'br/public:avm/res/container-registry/registry/task:0.1.1' = {
  name: 'build-task-${uniqueString(deployment().name, acr.name)}'
  params: {
    registryName: acr.name
    name: 'task-build-image'
    location: location
    enableTelemetry: enableAvmTelemetry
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
