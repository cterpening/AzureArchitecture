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

@description('SKU for the demo App Service plans. Select S1 for native Traffic Manager App Service endpoints.')
@allowed(['B1', 'S1'])
param appServiceSku string = 'B1'

@description('Traffic Manager routing method.')
@allowed(['Priority', 'Weighted', 'Performance', 'Geographic'])
param routingMethod string = 'Priority'

@description('Traffic Manager profile DNS label (must be globally unique).')
param profileName string = 'tm-profile-dev-sandbox'

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

type applicationGatewayOrigins = {
  @minLength(1)
  primaryPublicIpId: string
  @minLength(1)
  secondaryPublicIpId: string
  @minLength(1)
  @maxLength(253)
  listenerHost: string
  @minLength(1)
  probePath: string?
  @minValue(1)
  @maxValue(65535)
  probePort: int?
  @minValue(0)
  @maxValue(2147483647)
  dnsTtl: int?
}

@description('Use priority routing to two existing regional Application Gateway public IPs with DNS labels and a shared HTTPS listener.')
param gatewayOrigins applicationGatewayOrigins?

var gatewayIds = [toLower(gatewayOrigins.?primaryPublicIpId ?? ''), toLower(gatewayOrigins.?secondaryPublicIpId ?? '')]
var gatewayHost = gatewayOrigins.?listenerHost ?? ''
var validEndpoints = gatewayIds[0] != gatewayIds[1] && length(filter(gatewayIds, id => startsWith(id, '/subscriptions/') && contains(id, '/providers/microsoft.network/publicipaddresses/') && length(split(id, '/')) == 9)) == 2
var validListener = contains(gatewayHost, '.') && !contains(gatewayHost, '*') && !contains(gatewayHost, '/') && !contains(gatewayHost, ':') && !contains(gatewayHost, ' ') && startsWith(gatewayOrigins.?probePath ?? '/health', '/')
var effectiveRoutingMethod = gatewayOrigins == null ? routingMethod : ((validEndpoints && validListener) ? 'Priority' : fail('Supply two distinct gateway public IP resource IDs, a listener hostname and an absolute health path.'))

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

resource primaryPlan 'Microsoft.Web/serverfarms@2023-01-01' = if (gatewayOrigins == null) {
  name: primaryPlanName
  location: location
  tags: tags
  kind: 'linux'
  sku: {
    name: appServiceSku
    tier: appServiceSku == 'S1' ? 'Standard' : 'Basic'
  }
  properties: {
    reserved: true
  }
}

resource primaryApp 'Microsoft.Web/sites@2023-01-01' = if (gatewayOrigins == null) {
  name: primaryAppName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: primaryPlan!.id
    httpsOnly: true
    siteConfig: {
      alwaysOn: true
    }
  }
}

resource secondaryPlan 'Microsoft.Web/serverfarms@2023-01-01' = if (gatewayOrigins == null) {
  name: secondaryPlanName
  location: secondaryLocation
  tags: tags
  kind: 'linux'
  sku: {
    name: appServiceSku
    tier: appServiceSku == 'S1' ? 'Standard' : 'Basic'
  }
  properties: {
    reserved: true
  }
}

resource secondaryApp 'Microsoft.Web/sites@2023-01-01' = if (gatewayOrigins == null) {
  name: secondaryAppName
  location: secondaryLocation
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: secondaryPlan!.id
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
    ttl: gatewayOrigins.?dnsTtl ?? 30
    name: profileName
    location: 'global'
    tags: tags
    trafficRoutingMethod: effectiveRoutingMethod
    monitorConfig: {
      protocol: 'HTTPS'
      port: gatewayOrigins.?probePort ?? 443
      path: gatewayOrigins.?probePath ?? '/health'
      intervalInSeconds: 30
      timeoutInSeconds: 9
      toleratedNumberOfFailures: 3
    }
    endpoints: [
      {
        name: 'ep-primary'
        type: 'Microsoft.Network/trafficManagerProfiles/azureEndpoints'
        properties: {
          targetResourceId: gatewayOrigins == null ? primaryApp!.id : gatewayOrigins!.primaryPublicIpId
          ...(gatewayOrigins == null ? {} : {
            customHeaders: [
              { name: 'Host', value: gatewayOrigins!.listenerHost }
            ]
          })
          endpointStatus: 'Enabled'
          priority: 1
          weight: 100
        }
      }
      {
        name: 'ep-secondary'
        type: 'Microsoft.Network/trafficManagerProfiles/azureEndpoints'
        properties: {
          targetResourceId: gatewayOrigins == null ? secondaryApp!.id : gatewayOrigins!.secondaryPublicIpId
          ...(gatewayOrigins == null ? {} : {
            customHeaders: [
              { name: 'Host', value: gatewayOrigins!.listenerHost }
            ]
          })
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
output primaryAppUrl string? = gatewayOrigins == null ? 'https://${primaryApp!.properties.defaultHostName}' : null
output secondaryAppUrl string? = gatewayOrigins == null ? 'https://${secondaryApp!.properties.defaultHostName}' : null
