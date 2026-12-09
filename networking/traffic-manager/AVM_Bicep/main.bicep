@description('Primary Azure region.')
param location string = 'eastus2'

@description('Secondary Azure region for geo-failover.')
param secondaryLocation string = 'westus2'

@description('Deployment environment.')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Workload name used in resource naming.')
param workload string = 'tm'

@description('Owner tag value.')
param owner string = 'network-team'

@description('Cost center tag value.')
param costCenter string = 'CC-000'

@description('Data classification tag value.')
param dataClassification string = 'Internal'

@description('Traffic Manager routing method.')
@allowed(['Priority', 'Weighted', 'Performance', 'Geographic'])
param routingMethod string = 'Priority'

@description('Traffic Manager profile DNS label (must be globally unique).')
param profileName string = 'tm-profile-dev-sandbox'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var primaryPlanName = 'plan-${workload}-primary-${environment}'
var primaryAppName = 'app-${workload}-primary-${environment}'
var secondaryPlanName = 'plan-${workload}-secondary-${environment}'
var secondaryAppName = 'app-${workload}-secondary-${environment}'

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

resource primaryPlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: primaryPlanName
  location: location
  tags: tags
  kind: 'linux'
  sku: {
    name: 'B1'
    tier: 'Basic'
  }
  properties: {
    reserved: true
  }
}

resource primaryApp 'Microsoft.Web/sites@2023-01-01' = {
  name: primaryAppName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: primaryPlan.id
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
    }
  }
}

resource secondaryPlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: secondaryPlanName
  location: secondaryLocation
  tags: tags
  kind: 'linux'
  sku: {
    name: 'B1'
    tier: 'Basic'
  }
  properties: {
    reserved: true
  }
}

resource secondaryApp 'Microsoft.Web/sites@2023-01-01' = {
  name: secondaryAppName
  location: secondaryLocation
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: secondaryPlan.id
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
    }
  }
}

// The module enables the profile, leaves Traffic View disabled and sets the maximum number of returned answers to one unless the original profile supplies other values.
module tmProfileAvm 'br/public:avm/res/network/trafficmanagerprofile:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, profileName, 'tmProfile')}'
  params: {
    relativeName: profileName
    ttl: 30
    name: profileName
    location: 'global'
    tags: tags
    trafficRoutingMethod: routingMethod
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: '/health'
      intervalInSeconds: 30
      timeoutInSeconds: 9
      toleratedNumberOfFailures: 3
    }
    endpoints: [
      {
        name: 'ep-primary'
        type: 'Microsoft.Network/trafficManagerProfiles/azureEndpoints'
        properties: {
          targetResourceId: primaryApp.id
          endpointStatus: 'Enabled'
          priority: 1
          weight: 100
        }
      }
      {
        name: 'ep-secondary'
        type: 'Microsoft.Network/trafficManagerProfiles/azureEndpoints'
        properties: {
          targetResourceId: secondaryApp.id
          endpointStatus: 'Enabled'
          priority: 2
          weight: 100
        }
      }
    ]
    enableTelemetry: enableAvmTelemetry
  }
}

resource tmProfile 'Microsoft.Network/trafficManagerProfiles@2022-04-01' existing = {
  name: profileName
}

output trafficManagerFqdn string = tmProfile.properties.dnsConfig.fqdn
output primaryAppUrl string = 'https://${primaryApp.properties.defaultHostName}'
output secondaryAppUrl string = 'https://${secondaryApp.properties.defaultHostName}'
