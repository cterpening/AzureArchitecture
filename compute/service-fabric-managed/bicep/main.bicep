// Azure Service Fabric Managed Cluster
// Pattern #155 — compute/service-fabric-managed

@description('Azure region.')
param location string = 'eastus2'

@description('Environment tag.')
param environment string = 'dev'

@description('Workload tag.')
param workload string = 'sfmanaged'

@description('Owner tag.')
param owner string = 'platform-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('Admin username.')
param adminUsername string = 'sfadmin'

@secure()
@description('Admin password.')
param adminPassword string

var clusterName = 'sfmc-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource sfCluster 'Microsoft.ServiceFabric/managedClusters@2022-10-01-preview' = {
  name: clusterName
  location: location
  tags: tags
  sku: {
    name: 'Basic'
  }
  properties: {
    clusterUpgradeCadence: 'Wave0'
    dnsName: clusterName
    adminUserName: adminUsername
    adminPassword: adminPassword
    clientConnectionPort: 19000
    httpGatewayConnectionPort: 19080
    loadBalancingRules: [
      {
        frontendPort: 443
        backendPort: 443
        protocol: 'tcp'
        probeProtocol: 'tcp'
      }
    ]
  }
}

resource primaryNodeType 'Microsoft.ServiceFabric/managedClusters/nodeTypes@2022-10-01-preview' = {
  parent: sfCluster
  name: 'primary'
  properties: {
    isPrimary: true
    isStateless: false
    vmSize: 'Standard_D2s_v3'
    vmImagePublisher: 'MicrosoftWindowsServer'
    vmImageOffer: 'WindowsServer'
    vmImageSku: '2022-Datacenter'
    vmImageVersion: 'latest'
    vmInstanceCount: 3
    dataDiskSizeGB: 128
    applicationPorts: {
      startPort: 20000
      endPort: 30000
    }
    ephemeralPorts: {
      startPort: 49152
      endPort: 65534
    }
  }
}

output clusterName string = sfCluster.name
