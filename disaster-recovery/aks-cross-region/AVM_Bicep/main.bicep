@description('Primary Azure region')
param locationPrimary string = 'eastus'
@description('Secondary Azure region')
param locationSecondary string = 'westus2'
param environment string = 'dev'
param workload string = 'aks-dr'
param owner string = 'platform-team'
param costCenter string = 'CC-001'

@description('Create both AKS clusters, their system node pools, registry access and cluster diagnostics. Existing foundation deployments opt in explicitly.')
param deployClusters bool = false

@description('System pool size per region. The default matches the three-zone Terraform deployment.')
@minValue(1)
@maxValue(100)
param systemNodeCount int = 3

param systemNodeSize string = 'Standard_D4s_v3'

@description('Availability zones supported by the selected VM size in both regions. Use an empty array for a regional pool.')
param systemPoolZones string[] = ['1', '2', '3']

type IngressTargets = {
  @minLength(1)
  primary: string
  @minLength(1)
  secondary: string
}

@description('Optional public application ingress DNS names after the workloads are serving HTTPS /health in both clusters.')
param ingressTargets IngressTargets?

@sealed()
type ClusterVersions = { blue: string?, green: string? }

@description('Optional cluster control plane and node-pool versions, blue for primary and green for secondary.')
param clusterVersions ClusterVersions = {}

@sealed()
type ReleaseDns = {
  @minLength(1)
  zone: string
  @minLength(1)
  dnsResourceGroup: string
  @minLength(1)
  recordName: string
  @minLength(1)
  blueTarget: string
  @minLength(1)
  greenTarget: string
  activeSlot: 'blue' | 'green'
}

@description('Optional release CNAME in an existing VNet-linked private DNS zone.')
param releaseDns ReleaseDns?

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var releaseHosts = releaseDns == null
  ? []
  : [releaseDns!.blueTarget, releaseDns!.greenTarget, '${releaseDns!.recordName}.${releaseDns!.zone}']
var distinctReleaseHosts = length(union(releaseHosts, [])) == 3 && empty(filter(
  releaseHosts,
  host => host != toLower(host) || endsWith(host, '.')
))

module releaseAlias '../bicep/./release-dns.bicep' = if (releaseDns != null) {
  name: 'aks-release-${uniqueString(resourceGroup().id, releaseDns!.zone, releaseDns!.recordName)}'
  scope: resourceGroup(releaseDns!.dnsResourceGroup)
  params: {
    zoneName: releaseDns!.zone
    recordName: releaseDns!.recordName
    selectedTarget: distinctReleaseHosts
      ? (releaseDns!.activeSlot == 'blue' ? releaseDns!.blueTarget : releaseDns!.greenTarget)
      : fail('Use three different lowercase DNS names without trailing dots.')
    tags: tags
  }
}

var versions = [clusterVersions.?blue, clusterVersions.?green]
var regions = [
  { role: 'primary', location: locationPrimary }
  { role: 'secondary', location: locationSecondary }
]

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: 'Internal'
}
var acrName = replace('acr${workload}${environment}', '-', '')
var lawName = 'law-${workload}-${environment}'
var tmName = 'tm-${workload}-${environment}'
var uidName = 'uid-${workload}-${environment}'

resource uid 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: uidName
  location: locationPrimary
  tags: tags
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: locationPrimary
  tags: tags
  sku: {
    name: 'Premium'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    adminUserEnabled: false
  }
}

resource acrReplica 'Microsoft.ContainerRegistry/registries/replications@2023-07-01' = {
  parent: acr
  name: locationSecondary
  location: locationSecondary
  properties: {
    regionEndpointEnabled: true
    zoneRedundancy: 'Disabled'
  }
}

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: locationPrimary
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

// The module enables the profile, leaves Traffic View disabled and sets the maximum number of returned answers to one unless the original profile supplies other values.
module tmAvm 'br/public:avm/res/network/trafficmanagerprofile:0.4.0' = {
  name: 'avm-${uniqueString(deployment().name, tmName, 'tm')}'
  params: {
    relativeName: '${workload}-${environment}'
    ttl: 30
    name: tmName
    location: 'global'
    tags: tags
    trafficRoutingMethod: 'Priority'
    monitorConfig: {
      protocol: 'HTTPS'
      port: 443
      path: '/health'
      intervalInSeconds: 30
      timeoutInSeconds: 10
      toleratedNumberOfFailures: 3
    }
    enableTelemetry: enableAvmTelemetry
  }
}

resource tm 'Microsoft.Network/trafficManagerProfiles@2022-04-01' existing = {
  name: tmName
}

resource diagAcr 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-acr'
  scope: acr
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'ContainerRegistryRepositoryEvents'
        enabled: true
      }
      {
        category: 'ContainerRegistryLoginEvents'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
}

resource diagTm 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-tm'
  scope: tm
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'ProbeHealthStatusEvents'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
  dependsOn: [
    tmAvm
  ]
}

resource clusters 'Microsoft.ContainerService/managedClusters@2025-07-01' = [
  for (region, i) in regions: if (deployClusters) {
    name: 'aks-${workload}-${region.role}-${environment}'
    location: region.location
    tags: tags
    identity: {
      type: 'UserAssigned'
      userAssignedIdentities: {
        '${uid.id}': {}
      }
    }
    properties: {
      ...(versions[i] != null ? { kubernetesVersion: versions[i] } : {})
      dnsPrefix: '${workload}-${region.role}'
      enableRBAC: true
      agentPoolProfiles: [
        {
          ...(versions[i] != null ? { orchestratorVersion: versions[i] } : {})
          name: 'systempool'
          mode: 'System'
          count: systemNodeCount
          vmSize: systemNodeSize
          osType: 'Linux'
          osSKU: 'AzureLinux3'
          type: 'VirtualMachineScaleSets'
          availabilityZones: systemPoolZones
        }
      ]
      networkProfile: {
        networkPlugin: 'azure'
        networkPluginMode: 'overlay'
        loadBalancerSku: 'standard'
        outboundType: 'loadBalancer'
      }
    }
  }
]

// Read the registry's configured authorization mode without changing its existing permissions.
resource registryAuthorization 'Microsoft.ContainerRegistry/registries@2025-11-01' existing = {
  name: acr.name
}

module registryPull '../bicep/./registry-pull.bicep' = [
  for (region, i) in regions: if (deployClusters) {
    name: 'aks-pull-${region.role}-${uniqueString(acr.id, clusters[i].id)}'
    params: {
      registryName: acr.name
      useAbac: registryAuthorization.properties.?roleAssignmentMode == 'AbacRepositoryPermissions'
      kubeletPrincipalId: clusters[i]!.properties.identityProfile.kubeletidentity.objectId
    }
  }
]

resource clusterDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [
  for (region, i) in regions: if (deployClusters) {
    name: 'diag-aks-${region.role}'
    scope: clusters[i]
    properties: {
      workspaceId: law.id
      logs: [
        { category: 'kube-apiserver', enabled: true }
        { category: 'kube-controller-manager', enabled: true }
      ]
      metrics: [
        { category: 'AllMetrics', enabled: true }
      ]
    }
  }
]

resource routes 'Microsoft.Network/trafficManagerProfiles/externalEndpoints@2022-04-01' = [
  for (region, i) in regions: if (deployClusters && ingressTargets != null) {
    parent: tm
    name: region.role
    properties: {
      priority: i + 1
      target: region.role == 'primary' ? ingressTargets!.primary : ingressTargets!.secondary
      endpointStatus: 'Enabled'
    }
    dependsOn: [
      tmAvm
    ]
  }
]

output acrLoginServer string = acr.properties.loginServer
output tmFqdn string = tm.properties.dnsConfig.fqdn
output uidPrincipalId string = uid.properties.principalId
