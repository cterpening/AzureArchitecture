@description('Location')
param location string = 'eastus2'
@description('Environment')
param environment string = 'dev'
@description('Owner')
param owner string = 'data-team@example.com'
@description('Cost center')
param costCenter string = 'CC-DATA-001'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: 'databricks'
  ManagedBy: 'bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'internal'
}

// For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.
module databricksWorkspaceAvm 'br/public:avm/res/databricks/workspace:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, 'dbw-${environment}', 'databricksWorkspace')}'
  params: {
    name: 'dbw-${environment}'
    location: location
    tags: tags
    skuName: 'premium'
    disablePublicIp: true
    managedResourceGroupResourceId: '${subscription().id}/resourceGroups/rg-dbw-managed-${environment}'
    enableTelemetry: enableAvmTelemetry
  }
}

resource databricksWorkspace 'Microsoft.Databricks/workspaces@2023-02-01' existing = {
  name: 'dbw-${environment}'
}

output databricksWorkspaceId string = databricksWorkspace.id
output workspaceUrl string = databricksWorkspace.properties.workspaceUrl
