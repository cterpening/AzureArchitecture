@description('Azure region.')
param location string = 'eastus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name.')
param workload string = 'iotcentral'

@description('Owner tag.')
param owner string = 'iot-team'

@description('Cost center tag.')
param costCenter string = 'CC-000'

@description('Data classification tag.')
param dataClassification string = 'Internal'

@description('IoT Central display name.')
param displayName string = 'IoT Central Dev'

@description('Globally unique subdomain.')
param subdomain string = 'iotcentral-dev-sandbox'

@description('IoT Central SKU.')
@allowed(['ST0', 'ST1', 'ST2'])
param sku string = 'ST1'

var appName = 'iotc-${workload}-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource iotCentralApp 'Microsoft.IoTCentral/iotApps@2021-06-01' = {
  name: appName
  location: location
  tags: tags
  sku: {
    name: sku
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    displayName: displayName
    subdomain: subdomain
    template: 'iotc-pnp-preview@1.0.0'
  }
}

output applicationName string = iotCentralApp.name
output applicationUrl string = 'https://${subdomain}.azureiotcentral.com'
output systemIdentityPrincipalId string = iotCentralApp.identity.principalId
