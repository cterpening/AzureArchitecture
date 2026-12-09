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

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var sharedQueryName = 'query-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

module sharedQueryAvm 'br/public:avm/res/resource-graph/query:0.3.2' = {
  name: 'avm-${uniqueString(deployment().name, sharedQueryName, 'sharedQuery')}'
  params: {
    queryDescription: 'List all VMs with location, resource group, and tags'
    name: sharedQueryName
    location: location
    tags: tags
    query: 'Resources | where type =~ \'microsoft.compute/virtualmachines\' | project name, location, resourceGroup, tags | order by name asc'
    enableTelemetry: enableAvmTelemetry
  }
}

resource sharedQuery 'Microsoft.ResourceGraph/queries@2024-04-01' existing = {
  name: sharedQueryName
}

output sharedQueryId string = sharedQuery.id
