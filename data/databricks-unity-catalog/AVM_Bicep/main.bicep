@description('Azure region for all resources.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'dbx'

@description('Owner tag value.')
param owner string = 'data-platform-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Databricks SKU (standard or premium).')
@allowed(['standard', 'premium'])
param databricksSku string = 'premium'

@description('VNet address space.')
param addressSpace string = '10.20.0.0/16'

@description('Public subnet prefix for Databricks VNet injection.')
param publicSubnetPrefix string = '10.20.1.0/24'

@description('Private subnet prefix for Databricks VNet injection.')
param privateSubnetPrefix string = '10.20.2.0/24'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var workspaceName = 'dbw-${workload}-${environment}'
var storageAccountName = take(toLower(replace('stdbx${environment}uc', '-', '')), 24)
var vnetName = 'vnet-${workload}-${environment}'
var publicSubnetName = 'snet-dbx-pub-${environment}'
var privateSubnetName = 'snet-dbx-prv-${environment}'
var nsgName = 'nsg-dbx-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-04-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {}
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-04-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressSpace
      ]
    }
    subnets: [
      {
        name: publicSubnetName
        properties: {
          addressPrefix: publicSubnetPrefix
          networkSecurityGroup: {
            id: nsg.id
          }
          delegations: [
            {
              name: 'databricks-del'
              properties: {
                serviceName: 'Microsoft.Databricks/workspaces'
              }
            }
          ]
        }
      }
      {
        name: privateSubnetName
        properties: {
          addressPrefix: privateSubnetPrefix
          networkSecurityGroup: {
            id: nsg.id
          }
          delegations: [
            {
              name: 'databricks-del'
              properties: {
                serviceName: 'Microsoft.Databricks/workspaces'
              }
            }
          ]
        }
      }
    ]
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
}

// For settings omitted by the original workspace, the variant enables secure cluster connectivity without public compute IPs, uses Standard_GRS for managed storage, and selects the 10.139 managed VNet prefix. The workspace front end remains public. An explicit networking or encryption setting in the original takes precedence.
module databricksWorkspaceAvm 'br/public:avm/res/databricks/workspace:0.12.1' = {
  name: 'avm-${uniqueString(deployment().name, workspaceName, 'databricksWorkspace')}'
  params: {
    name: workspaceName
    location: location
    tags: tags
    skuName: databricksSku
    disablePublicIp: true
    managedResourceGroupResourceId: resourceId(
      'Microsoft.Resources/resourceGroups',
      'rg-managed-${workload}-${environment}'
    )
    customVirtualNetworkResourceId: vnet.id
    customPublicSubnetName: publicSubnetName
    customPrivateSubnetName: privateSubnetName
    enableTelemetry: enableAvmTelemetry
  }
}

resource databricksWorkspace 'Microsoft.Databricks/workspaces@2023-02-01' existing = {
  name: workspaceName
}

output workspaceUrl string = databricksWorkspace.properties.workspaceUrl
output workspaceId string = databricksWorkspace.id
output storageAccountName string = storageAccount.name
output vnetId string = vnet.id
