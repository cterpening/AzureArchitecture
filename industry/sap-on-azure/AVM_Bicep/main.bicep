targetScope = 'subscription'

import { internetEdgeConfig } from '../bicep/modules/internet-edge-type.bicep'
@description('Optional SAP Web Dispatcher, support and Cloud Connector paths.')
param internetEdge internetEdgeConfig?

import { sapApplicationSettings } from '../bicep/modules/sap-application-type.bicep'
@description('Private Linux SAP application tier with ENSA2 high availability.')
param sapApplication sapApplicationSettings?
var hanaProtected = fenceHana || sapApplication != null

@description('Project identifier for resource naming (lowercase alphanumeric, max 12 chars)')
@maxLength(12)
param projectName string

@description('Deployment environment')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for all resources')
param location string = 'eastus2'

@description('SAP System ID (3 uppercase alphanumeric characters)')
@minLength(3)
@maxLength(3)
param sapSid string

@description('SAP ASCS instance number (0-97)')
@minValue(0)
@maxValue(97)
param sapAscsInstanceNum int = 0

@description('Admin username for all SAP VMs')
param adminUsername string = 'sapadmin'

@description('SSH public key for VM admin authentication')
@secure()
param adminSshPublicKey string

@description('Deploy HA pair with internal load balancers')
param enableHa bool = true
@description('Use the HANA instance 00 pair with Azure power fencing, private cluster inventory and load-balancer probe 62500.')
param fenceHana bool = false

@description('VM size for ASCS/ERS nodes')
param ascsVmSize string = 'Standard_D4s_v5'

@description('OS disk size for ASCS VMs in GB')
param ascsOsDiskSizeGb int = 128

@description('Number of SAP application server VMs')
@minValue(1)
@maxValue(20)
param appServerCount int = 2

@description('VM size for application servers')
param appVmSize string = 'Standard_D8s_v5'

@description('OS disk size for application server VMs in GB')
param appOsDiskSizeGb int = 128

@description('VM size for HANA DB nodes')
param hanaVmSize string = 'Standard_E16s_v5'

@description('HANA OS disk size in GB')
param hanaOsDiskSizeGb int = 256

@description('HANA /hana/data disk size in GB')
param hanaDataDiskSizeGb int = 512

@description('HANA /hana/log disk size in GB')
param hanaLogDiskSizeGb int = 256

@description('HANA /hana/shared disk size in GB')
param hanaSharedDiskSizeGb int = 256

@description('HANA /hana/backup disk size in GB')
param hanaBackupDiskSizeGb int = 1024

@description('CIDR block for the virtual network')
param vnetAddressSpace string = '10.1.0.0/16'

@description('CIDR for SAP application tier subnet')
param subnetAppPrefix string = '10.1.0.0/24'

@description('CIDR for SAP database tier subnet')
param subnetDbPrefix string = '10.1.1.0/24'

@description('CIDR for management subnet')
param subnetMgmtPrefix string = '10.1.2.0/24'

@description('CIDR for Azure NetApp Files delegated subnet')
param subnetAnfPrefix string = '10.1.3.0/24'

@description('CIDR for AzureBastionSubnet (/27 or larger)')
param subnetBastionPrefix string = '10.1.4.0/27'

@description('Deploy Azure Bastion for secure VM management')
param enableBastion bool = false

@description('Enable the landscape cluster and probe paths.')
param landscapeNetworking bool = false
@maxLength(2)
param siteCode string = ''
@description('Paired instance 00 HANA database subnet for cross-region replication.')
param replicationPeerPrefix string?

@description('Deploy Azure NetApp Files for shared SAP volumes')
param enableAnf bool = false

@description('Azure NetApp Files service level')
@allowed(['Standard', 'Premium', 'Ultra'])
param anfServiceLevel string = 'Premium'

@description('ANF capacity pool size in TiB')
@minValue(4)
@maxValue(500)
param anfPoolSizeTib int = 4

@description('Log Analytics workspace retention in days')
@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

@description('Additional tags merged onto every resource')
param tags object = {}

// ---------------------------------------------------------------------------
// Locals
// ---------------------------------------------------------------------------

@description('Opt in to Azure Verified Modules usage telemetry.')
param enableAvmTelemetry bool = false

var suffix = substring(uniqueString(subscription().subscriptionId, projectName, environment), 0, 6)
var sapSidLower = toLower(sapSid)
var resourceGroupName = 'rg-${projectName}-${environment}-${suffix}'

var commonTags = union(
  {
    Environment: environment
    Workload: projectName
    ManagedBy: 'Bicep'
    Owner: 'Platform-Team'
    CostCenter: 'Engineering'
    DataClassification: 'Confidential'
  },
  tags
)

// ---------------------------------------------------------------------------
// Resource Group
// ---------------------------------------------------------------------------

resource rg 'Microsoft.Resources/resourceGroups@2022-09-01' = {
  name: resourceGroupName
  location: location
  tags: commonTags
}

// ---------------------------------------------------------------------------
// Networking Module
// ---------------------------------------------------------------------------

module networking '../bicep/modules/networking.bicep' = {
  name: 'networking'
  scope: rg
  params: {
    location: location
    projectName: projectName
    environment: environment
    suffix: suffix
    sapSidLower: sapSidLower
    vnetAddressSpace: vnetAddressSpace
    subnetAppPrefix: subnetAppPrefix
    subnetDbPrefix: subnetDbPrefix
    subnetMgmtPrefix: subnetMgmtPrefix
    subnetAnfPrefix: subnetAnfPrefix
    subnetBastionPrefix: subnetBastionPrefix
    enableBastion: enableBastion
    landscapeNetworking: landscapeNetworking || sapApplication != null
    fenceHana: hanaProtected
    sapApplication: sapApplication
    internetEdge: internetEdge
    replicationPeerPrefix: replicationPeerPrefix
    ascsInstance: sapAscsInstanceNum
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Compute Module
// ---------------------------------------------------------------------------

module compute 'modules/compute.bicep' = {
  name: 'compute'
  scope: rg
  params: {
    enableAvmTelemetry: enableAvmTelemetry

    location: location
    projectName: projectName
    environment: environment
    sapSidLower: sapSidLower
    sapAscsInstanceNum: sapAscsInstanceNum
    adminUsername: adminUsername
    adminSshPublicKey: adminSshPublicKey
    enableHa: enableHa
    fenceHana: hanaProtected
    sapApplication: sapApplication
    siteCode: landscapeNetworking || hanaProtected ? siteCode : ''
    ascsVmSize: ascsVmSize
    ascsOsDiskSizeGb: ascsOsDiskSizeGb
    appServerCount: appServerCount
    appVmSize: appVmSize
    appOsDiskSizeGb: appOsDiskSizeGb
    hanaVmSize: hanaVmSize
    hanaOsDiskSizeGb: hanaOsDiskSizeGb
    hanaDataDiskSizeGb: hanaDataDiskSizeGb
    hanaLogDiskSizeGb: hanaLogDiskSizeGb
    hanaSharedDiskSizeGb: hanaSharedDiskSizeGb
    hanaBackupDiskSizeGb: hanaBackupDiskSizeGb
    subnetAppId: networking.outputs.subnetAppId
    subnetDbId: networking.outputs.subnetDbId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Key Vault Module
// ---------------------------------------------------------------------------

module keyVault '../bicep/modules/key-vault.bicep' = {
  name: 'keyVault'
  scope: rg
  params: {
    location: location
    projectName: projectName
    environment: environment
    suffix: suffix
    subnetAppId: networking.outputs.subnetAppId
    subnetDbId: networking.outputs.subnetDbId
    subnetMgmtId: networking.outputs.subnetMgmtId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Monitoring Module
// ---------------------------------------------------------------------------

module monitoring '../bicep/modules/monitoring.bicep' = {
  name: 'monitoring'
  scope: rg
  params: {
    location: location
    projectName: projectName
    environment: environment
    suffix: suffix
    logRetentionDays: logRetentionDays
    keyVaultId: keyVault.outputs.keyVaultId
    tags: commonTags
  }
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

output resourceGroupName string = rg.name
output sapApplicationCluster object? = sapApplication != null ? compute.outputs.sapApplicationCluster : null
output hanaCluster object? = hanaProtected ? compute.outputs.hanaCluster : null
output vnetId string = networking.outputs.vnetId
output keyVaultUri string = keyVault.outputs.keyVaultUri
output logAnalyticsWorkspaceId string = monitoring.outputs.workspaceId
