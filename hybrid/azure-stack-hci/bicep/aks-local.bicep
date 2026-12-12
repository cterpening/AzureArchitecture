@export()
@sealed()
type AksLocalSettings = {
  clusterName: string
  customLocationId: string
  logicalNetworkId: string
  controlPlaneIP: string
  kubernetesVersion: string
  vmSize: string
  adminGroupId: string
  sshPublicKey: string
  repository: string
  branch: string
  path: string
  gitSecret: string?
}
param settings AksLocalSettings
param location string
param tags object

var address = !contains(settings.controlPlaneIP, ':') && parseCidr('${settings.controlPlaneIP}/32').network == settings.controlPlaneIP ? settings.controlPlaneIP : fail('Supply a reserved control-plane IPv4 address.')
var custom = split(toLower(settings.customLocationId), '/')
var network = split(toLower(settings.logicalNetworkId), '/')
func validId(p array) bool => length(p) == 9 && p[0] == '' && p[1] == 'subscriptions' && !empty(p[2]) && p[3] == 'resourcegroups' && !empty(p[4]) && p[5] == 'providers' && !empty(p[8])
func digits(n string) bool => !empty(n) && reduce(range(0, length(n)), true, (valid, i) => valid && contains('0123456789', substring(n, i, 1)))
var versionParts = split(settings.kubernetesVersion, '.')

resource arc 'Microsoft.Kubernetes/connectedClusters@2024-01-01' = {
  name: settings.clusterName
  location: location
  tags: tags
  kind: 'ProvisionedCluster'
  identity: { type: 'SystemAssigned' }
  properties: {
    agentPublicKeyCertificate: ''
    aadProfile: { adminGroupObjectIDs: [settings.adminGroupId], enableAzureRBAC: false }
  }
}

resource instance 'Microsoft.HybridContainerService/provisionedClusterInstances@2024-01-01' = {
  name: 'default'
  scope: arc
  extendedLocation: {
    type: 'CustomLocation'
    name: validId(custom) && custom[6] == 'microsoft.extendedlocation' && custom[7] == 'customlocations' ? settings.customLocationId : fail('Supply an Azure Local custom location resource ID.')
  }
  properties: {
    kubernetesVersion: length(versionParts) == 3 && reduce(versionParts, true, (valid, part) => valid && digits(part)) ? settings.kubernetesVersion : fail('Supply an exact site-supported Kubernetes version.')
    linuxProfile: { ssh: { publicKeys: [{ keyData: settings.sshPublicKey }] } }
    controlPlane: { count: 3, vmSize: settings.vmSize, controlPlaneEndpoint: { hostIP: address } }
    agentPoolProfiles: [{
      name: 'edge'
      count: 2
      vmSize: settings.vmSize
      osType: 'Linux'
      nodeLabels: { workload: 'edge' }
    }]
    networkProfile: { networkPolicy: 'calico', loadBalancerProfile: { count: 1 } }
    cloudProviderProfile: {
      infraNetworkProfile: {
        vnetSubnetIds: [validId(network) && network[6] == 'microsoft.azurestackhci' && network[7] == 'logicalnetworks' ? settings.logicalNetworkId : fail('Supply an Azure Local logical network resource ID.')]
      }
    }
  }
}

resource extension 'Microsoft.KubernetesConfiguration/extensions@2024-11-01' = {
  name: 'flux'
  scope: arc
  identity: { type: 'SystemAssigned' }
  properties: { extensionType: 'microsoft.flux', releaseTrain: 'stable', autoUpgradeMinorVersion: true }
  dependsOn: [instance]
}

resource delivery 'Microsoft.KubernetesConfiguration/fluxConfigurations@2025-04-01' = {
  name: 'edge-receipts'
  scope: arc
  properties: {
    namespace: 'edge-receipts'
    scope: 'namespace'
    sourceKind: 'GitRepository'
    gitRepository: {
      url: startsWith(settings.repository, 'https://') && !contains(settings.repository, '@') ? settings.repository : fail('Supply an HTTPS repository URL without credentials.')
      repositoryRef: { branch: !empty(trim(settings.branch)) ? settings.branch : fail('Supply a protected Git branch.') }
      syncIntervalInSeconds: 60
      ...(!empty(settings.?gitSecret) ? { localAuthRef: settings.gitSecret! } : {})
    }
    kustomizations: {
      receipts: {
        path: startsWith(settings.path, './') && !contains(settings.path, '..') ? settings.path : fail('Supply a relative repository path.')
        prune: true
        force: false
        timeoutInSeconds: 300
      }
    }
  }
  dependsOn: [extension]
}
