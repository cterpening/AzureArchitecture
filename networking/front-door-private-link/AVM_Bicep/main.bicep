// =============================================================================
// Azure Front Door Premium + Private Link Origins — Pattern #109
// CDN profile, endpoint, origin group, origin, route, and diagnostics
// =============================================================================

@description('Project name used as a base for resource naming.')
param projectName string

@description('Deployment environment (e.g. dev, staging, prod).')
param environment string

@description('Azure region for diagnostic resources (Front Door is global).')
param location string = resourceGroup().location

@description('Short suffix appended to resource names for uniqueness.')
param resourceSuffix string

@description('Hostname of the backend origin (e.g. app.example.com).')
param originHostName string = 'app.example.com'

@description('Log Analytics workspace retention in days.')
param logRetentionDays int = 30

@description('Workload owner tag value.')
param owner string

@description('Cost centre tag value.')
param costCenter string

// ---------------------------------------------------------------------------
// Variables
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var baseName = '${projectName}-${environment}-${resourceSuffix}'
var tags = {
  Project: projectName
  Environment: environment
  Owner: owner
  CostCenter: costCenter
  ManagedBy: 'Bicep'
  Pattern: 'front-door-private-link'
}

// ---------------------------------------------------------------------------
// Log Analytics Workspace (for diagnostics)
// ---------------------------------------------------------------------------

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: 'log-${baseName}'
  location: location
  tags: tags
  properties: {
    retentionInDays: logRetentionDays
    sku: {
      name: 'PerGB2018'
    }
  }
}

// ---------------------------------------------------------------------------
// Front Door Premium Profile
// ---------------------------------------------------------------------------

// Front Door waits 60 seconds for the origin response when the starter omits the timeout.
module frontDoorProfileAvm 'br/public:avm/res/cdn/profile:0.20.0' = {
  name: 'avm-${uniqueString(deployment().name, 'afd-${baseName}', 'frontDoorProfile')}'
  params: {
    name: 'afd-${baseName}'
    location: 'global'
    tags: tags
    sku: 'Premium_AzureFrontDoor'
    enableTelemetry: enableAvmTelemetry
  }
}

resource frontDoorProfile 'Microsoft.Cdn/profiles@2023-05-01' existing = {
  name: 'afd-${baseName}'
}

// ---------------------------------------------------------------------------
// Front Door Endpoint
// ---------------------------------------------------------------------------

resource frontDoorEndpoint 'Microsoft.Cdn/profiles/afdEndpoints@2023-05-01' = {
  name: 'endpoint-${baseName}'
  parent: frontDoorProfile
  location: 'global'
  properties: {
    enabledState: 'Enabled'
  }
  dependsOn: [
    frontDoorProfileAvm
  ]
}

// ---------------------------------------------------------------------------
// Origin Group
// ---------------------------------------------------------------------------

resource originGroup 'Microsoft.Cdn/profiles/originGroups@2023-05-01' = {
  name: 'og-${baseName}'
  parent: frontDoorProfile
  properties: {
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
      additionalLatencyInMilliseconds: 50
    }
    healthProbeSettings: {
      probePath: '/health'
      probeRequestType: 'HEAD'
      probeProtocol: 'Https'
      probeIntervalInSeconds: 100
    }
    sessionAffinityState: 'Disabled'
  }
  dependsOn: [
    frontDoorProfileAvm
  ]
}

// ---------------------------------------------------------------------------
// Origin
// ---------------------------------------------------------------------------

resource origin 'Microsoft.Cdn/profiles/originGroups/origins@2023-05-01' = {
  name: 'origin-${baseName}'
  parent: originGroup
  properties: {
    hostName: originHostName
    httpPort: 80
    httpsPort: 443
    originHostHeader: originHostName
    priority: 1
    weight: 1000
    enabledState: 'Enabled'
    enforceCertificateNameCheck: true
  }
}

// ---------------------------------------------------------------------------
// Route
// ---------------------------------------------------------------------------

resource route 'Microsoft.Cdn/profiles/afdEndpoints/routes@2023-05-01' = {
  name: 'route-${baseName}'
  parent: frontDoorEndpoint
  dependsOn: [
    origin
  ]
  properties: {
    originGroup: {
      id: originGroup.id
    }
    supportedProtocols: [
      'Https'
    ]
    patternsToMatch: [
      '/*'
    ]
    forwardingProtocol: 'HttpsOnly'
    linkToDefaultDomain: 'Enabled'
    httpsRedirect: 'Enabled'
    enabledState: 'Enabled'
  }
}

// ---------------------------------------------------------------------------
// Diagnostic Setting on Front Door Profile
// ---------------------------------------------------------------------------

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-${baseName}'
  scope: frontDoorProfile
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'FrontDoorAccessLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'FrontDoorHealthProbeLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
      {
        category: 'FrontDoorWebApplicationFirewallLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: logRetentionDays
        }
      }
    ]
  }
  dependsOn: [
    frontDoorProfileAvm
  ]
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output frontDoorProfileId string = frontDoorProfile.id
output frontDoorEndpointHostName string = frontDoorEndpoint.properties.hostName
output originGroupId string = originGroup.id
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
