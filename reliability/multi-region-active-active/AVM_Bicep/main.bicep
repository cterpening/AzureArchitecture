@description('Primary Azure region')
param primaryLocation string = 'eastus'

@description('Secondary Azure region')
param secondaryLocation string = 'westus2'

@description('Environment tag value')
param environment string = 'dev'

@description('Workload name')
param workload string = 'multi-region-aa'

@description('Owner tag value')
param owner string = 'platform-team'

@description('Cost center tag value')
param costCenter string = 'CC-001'

@description('Data classification tag value')
param dataClassification string = 'Internal'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}

var aspPrimaryName = 'asp-${workload}-primary-${environment}'
var aspSecondaryName = 'asp-${workload}-secondary-${environment}'
var appPrimaryName = 'app-${workload}-primary-${environment}'
var appSecondaryName = 'app-${workload}-secondary-${environment}'
var afdProfileName = 'afd-${workload}-${environment}'

resource aspPrimary 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: aspPrimaryName
  location: primaryLocation
  tags: tags
  sku: {
    name: 'P1v3'
    tier: 'PremiumV3'
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

resource appPrimary 'Microsoft.Web/sites@2023-01-01' = {
  name: appPrimaryName
  location: primaryLocation
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: aspPrimary.id
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'DOTNETCORE|10.0'
    }
  }
}

resource aspSecondary 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: aspSecondaryName
  location: secondaryLocation
  tags: tags
  sku: {
    name: 'P1v3'
    tier: 'PremiumV3'
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

resource appSecondary 'Microsoft.Web/sites@2023-01-01' = {
  name: appSecondaryName
  location: secondaryLocation
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: aspSecondary.id
    siteConfig: {
      alwaysOn: true
      linuxFxVersion: 'DOTNETCORE|10.0'
    }
  }
}

// Front Door waits 60 seconds for the origin response when the starter omits the timeout.
module afdProfileAvm 'br/public:avm/res/cdn/profile:0.20.0' = {
  name: 'avm-${uniqueString(deployment().name, afdProfileName, 'afdProfile')}'
  params: {
    name: afdProfileName
    location: 'global'
    tags: tags
    sku: 'Standard_AzureFrontDoor'
    enableTelemetry: enableAvmTelemetry
  }
}

resource afdProfile 'Microsoft.Cdn/profiles@2023-05-01' existing = {
  name: afdProfileName
}

resource afdEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2023-05-01' = {
  parent: afdProfile
  name: 'fde-${workload}-${environment}'
  location: 'global'
  properties: {
    enabledState: 'Enabled'
  }
  dependsOn: [
    afdProfileAvm
  ]
}

resource originGroup 'Microsoft.Cdn/profiles/originGroups@2023-05-01' = {
  parent: afdProfile
  name: 'fog-${workload}'
  properties: {
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
    }
    healthProbeSettings: {
      probePath: '/health'
      probeRequestType: 'HEAD'
      probeProtocol: 'Https'
      probeIntervalInSeconds: 30
    }
  }
  dependsOn: [
    afdProfileAvm
  ]
}

resource originPrimary 'Microsoft.Cdn/profiles/originGroups/origins@2023-05-01' = {
  parent: originGroup
  name: 'origin-primary'
  properties: {
    hostName: appPrimary.properties.defaultHostName
    httpPort: 80
    httpsPort: 443
    originHostHeader: appPrimary.properties.defaultHostName
    priority: 1
    weight: 500
    enabledState: 'Enabled'
  }
}

resource originSecondary 'Microsoft.Cdn/profiles/originGroups/origins@2023-05-01' = {
  parent: originGroup
  name: 'origin-secondary'
  properties: {
    hostName: appSecondary.properties.defaultHostName
    httpPort: 80
    httpsPort: 443
    originHostHeader: appSecondary.properties.defaultHostName
    priority: 1
    weight: 500
    enabledState: 'Enabled'
  }
}

resource afdRoute 'Microsoft.Cdn/profiles/afdEndpoints/routes@2023-05-01' = {
  parent: afdEndpoint
  name: 'route-default'
  properties: {
    originGroup: {
      id: originGroup.id
    }
    originPath: '/'
    supportedProtocols: [
      'Http'
      'Https'
    ]
    patternsToMatch: [
      '/*'
    ]
    forwardingProtocol: 'HttpsOnly'
    httpsRedirect: 'Enabled'
    enabledState: 'Enabled'
  }
}
