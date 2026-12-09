@minLength(3)
@maxLength(17)
param namePrefix string
param location string = resourceGroup().location
param webSubnetId string
param webSubnetCidr string
param netappSubnetId string
param mysqlSubnetId string
param mysqlPrivateDnsZoneId string
param gatewayBackendPoolId string
param galleryImageVersionId string
param identityId string
param identityClientId string
param adminSshPublicKey string
param adminUsername string = 'moodleops'
param wwwroot string
@minLength(71)
@maxLength(71)
param appImageId string
param databaseSecretUri string
@secure()
param mysqlAdminPassword string
param bootstrapHostCidr string = ''
param tags object = {}
param logAnalyticsWorkspaceId string = ''

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var labels = union(
  {
    Environment: 'dev'
    Workload: 'Moodle'
    ManagedBy: 'Bicep'
    Owner: 'unassigned'
    CostCenter: 'unassigned'
    DataClassification: 'Unclassified'
  },
  tags
)

var volumeName = 'moodledata'
var subnetCidr = parseCidr(webSubnetCidr)
var appRule = {
  ruleIndex: empty(bootstrapHostCidr) ? 1 : 2
  allowedClients: contains(webSubnetCidr, '.') && subnetCidr.cidr > 0 && split(webSubnetCidr, '/')[0] == subnetCidr.network
    ? webSubnetCidr
    : fail('Use the exact network-aligned IPv4 web subnet CIDR.')
  nfsv41: true
  unixReadWrite: true
  unixReadOnly: false
  hasRootAccess: false
}
var bootstrapRules = empty(bootstrapHostCidr)
  ? []
  : [
      {
        ruleIndex: 1
        allowedClients: contains(bootstrapHostCidr, '.') && parseCidr(bootstrapHostCidr).cidr == 32
          ? bootstrapHostCidr
          : fail('Bootstrap root requires a single IPv4 /32.')
        nfsv41: true
        unixReadWrite: true
        unixReadOnly: false
        hasRootAccess: true
      }
    ]
module accountAvm 'br/public:avm/res/net-app/net-app-account:0.12.5' = {
  name: 'avm-${uniqueString(deployment().name, 'anf-${namePrefix}', 'account')}'
  params: {
    name: 'anf-${namePrefix}'
    location: location
    tags: labels
    enableTelemetry: enableAvmTelemetry
  }
}

resource account 'Microsoft.NetApp/netAppAccounts@2023-05-01' existing = {
  name: 'anf-${namePrefix}'
}
resource pool 'Microsoft.NetApp/netAppAccounts/capacityPools@2023-05-01' = {
  parent: account
  name: 'standard'
  location: location
  tags: labels
  properties: {
    size: 4398046511104
    serviceLevel: 'Standard'
  }
  dependsOn: [
    accountAvm
  ]
}
resource volume 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2023-05-01' = {
  parent: pool
  name: volumeName
  location: location
  tags: labels
  properties: {
    creationToken: volumeName
    serviceLevel: 'Standard'
    usageThreshold: 107374182400
    subnetId: netappSubnetId
    networkFeatures: 'Standard'
    protocolTypes: ['NFSv4.1']
    exportPolicy: {
      rules: concat(bootstrapRules, [appRule])
    }
  }
}
resource mysql 'Microsoft.DBforMySQL/flexibleServers@2024-12-30' = {
  name: 'mysql-${namePrefix}'
  location: location
  tags: labels
  sku: { name: 'Standard_D2ds_v4', tier: 'GeneralPurpose' }
  properties: {
    version: '8.4'
    administratorLogin: 'moodlebootstrap'
    administratorLoginPassword: mysqlAdminPassword
    network: {
      publicNetworkAccess: 'Disabled'
      delegatedSubnetResourceId: mysqlSubnetId
      privateDnsZoneResourceId: mysqlPrivateDnsZoneId
    }
    storage: { storageSizeGB: 32 }
    backup: { backupRetentionDays: 7 }
  }
}
resource database 'Microsoft.DBforMySQL/flexibleServers/databases@2024-12-30' = {
  parent: mysql
  name: 'moodle'
  properties: { charset: 'utf8mb4', collation: 'utf8mb4_unicode_ci' }
}
resource mysqlMetrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(logAnalyticsWorkspaceId)) {
  name: 'moodle-mysql-metrics'
  scope: mysql
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    metrics: [{ category: 'AllMetrics', enabled: true }]
  }
}
var nfsSource = '${volume.properties.mountTargets[0].ipAddress}:/${volumeName}'
var settings = {
  nfs_source: nfsSource
  database_host: mysql.properties.fullyQualifiedDomainName
  identity_client_id: identityClientId
  database_secret_uri: databaseSecretUri
  wwwroot: startsWith(wwwroot, 'https://') && !endsWith(wwwroot, '/')
    ? wwwroot
    : fail('Provide an HTTPS origin without a trailing slash.')
  app_image_id: startsWith(appImageId, 'sha256:')
    ? appImageId
    : fail('Provide the immutable Docker image ID baked into the gallery image.')
}
resource web 'Microsoft.Compute/virtualMachineScaleSets@2024-07-01' = {
  name: 'vmss-${namePrefix}'
  location: location
  tags: labels
  sku: { name: 'Standard_D2s_v5', tier: 'Standard', capacity: 2 }
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: { '${identityId}': {} }
  }
  properties: {
    orchestrationMode: 'Uniform'
    overprovision: false
    singlePlacementGroup: false
    upgradePolicy: { mode: 'Manual' }
    virtualMachineProfile: {
      osProfile: {
        computerNamePrefix: namePrefix
        adminUsername: adminUsername
        customData: base64(replace(
          loadTextContent('../bicep/../bootstrap.sh'),
          '__SETTINGS_B64__',
          base64(string(settings))
        ))
        linuxConfiguration: {
          disablePasswordAuthentication: true
          ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: adminSshPublicKey }] }
        }
      }
      storageProfile: {
        imageReference: { id: galleryImageVersionId }
        osDisk: { caching: 'ReadWrite', createOption: 'FromImage', managedDisk: { storageAccountType: 'Premium_LRS' } }
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'web'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'private'
                  properties: {
                    primary: true
                    subnet: { id: webSubnetId }
                    applicationGatewayBackendAddressPools: [{ id: gatewayBackendPoolId }]
                  }
                }
              ]
            }
          }
        ]
      }
    }
  }
  dependsOn: [database]
}
output mountSource string = nfsSource
output mysqlHost string = mysql.properties.fullyQualifiedDomainName
output scaleSet string = web.name
