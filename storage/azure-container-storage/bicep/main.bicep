@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'container-storage'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var aksName = 'aks-${workload}-${environment}'

resource aksCluster 'Microsoft.ContainerService/managedClusters@2023-07-01' = {
  name: aksName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    dnsPrefix: aksName
    agentPoolProfiles: [
      {
        name: 'system'
        count: 3
        vmSize: 'Standard_L8s_v3'
        osType: 'Linux'
        mode: 'System'
      }
    ]
  }
}

resource containerStorageExtension 'Microsoft.KubernetesConfiguration/extensions@2023-05-01' = {
  name: 'azurecontainerstorage'
  scope: aksCluster
  properties: {
    extensionType: 'microsoft.azurecontainerstorage'
    autoUpgradeMinorVersion: true
    releaseTrain: 'stable'
    configurationSettings: {
      'global.cli.activeControl': 'true'
    }
  }
}
