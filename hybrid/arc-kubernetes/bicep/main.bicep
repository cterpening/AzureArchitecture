@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'arck8s'

@description('Owner tag')
param owner string = 'platform-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-HYB-001'

var arcClusterName = 'arc-k8s-${workload}-${environment}'
var logWorkspaceName = 'log-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource logWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logWorkspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// Arc Connected Cluster — Azure-side resource representation
// Register from on-premises with: az connectedk8s connect --name <name> --resource-group <rg>
resource arcCluster 'Microsoft.Kubernetes/connectedClusters@2023-11-01-preview' = {
  name: arcClusterName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  kind: 'ProvisionedCluster'
  properties: {
    agentPublicKeyCertificate: ''
    aadProfile: {
      enableAzureRBAC: true
      adminGroupObjectIDs: []
    }
  }
}

output arcClusterId string = arcCluster.id
output logWorkspaceId string = logWorkspace.id
