@description('Location for all resources')
param location string = 'eastus2'

@description('Environment tag')
param environment string = 'dev'

@description('Workload name')
param workload string = 'resgraph'

@description('Owner tag')
param owner string = 'governance-team@example.com'

@description('Cost center tag')
param costCenter string = 'CC-GOV-001'

var sharedQueryName = 'query-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

resource sharedQuery 'Microsoft.ResourceGraph/queries@2020-04-01-preview' = {
  name: sharedQueryName
  location: location
  tags: tags
  properties: {
    query: 'Resources | where type =~ \'microsoft.compute/virtualmachines\' | project name, location, resourceGroup, tags | order by name asc'
    description: 'List all VMs with location, resource group, and tags'
  }
}

output sharedQueryId string = sharedQuery.id
