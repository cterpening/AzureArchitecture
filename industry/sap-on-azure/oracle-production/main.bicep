param prefix string
param location string = resourceGroup().location
param appSubnetId string
param databaseSubnetId string
param observerSubnetId string
@minLength(2)
@maxLength(2)
param zones string[] = ['1','2']
type HostProfile = { image_id: string, size: string }
param profiles { dispatcher: HostProfile, application: HostProfile, central: HostProfile, database: HostProfile, observer: HostProfile }
param sshPublicKey string
param adminUsername string = 'sapops'
type Capacity = int
param diskGiB { data: Capacity, redo_a: Capacity, redo_b: Capacity, recovery: Capacity }
param logAnalyticsWorkspaceId string
param tags object = {}
var resourceTags = union({ Environment: 'Production', Workload: 'SAP-Oracle', ManagedBy: 'Bicep', Owner: 'SAPBasis', CostCenter: 'ERP', DataClassification: 'Confidential' }, tags)
var zonePair = length(union(zones,zones)) == 2 ? zones : fail('Use two distinct availability zones.')
var subnetIds = [toLower(appSubnetId), toLower(databaseSubnetId), toLower(observerSubnetId)]
var observerId = length(union(subnetIds,subnetIds)) == 3 ? observerSubnetId : fail('Use separate application, database and Data Guard observer subnets.')
var roles = [
  { role: 'dispatcher', subnet: appSubnetId, profile: profiles.dispatcher }
  { role: 'application', subnet: appSubnetId, profile: profiles.application }
  { role: 'central', subnet: appSubnetId, profile: profiles.central }
  { role: 'database', subnet: databaseSubnetId, profile: profiles.database }
  { role: 'observer', subnet: observerId, profile: profiles.observer }
]
var nodes = flatten(map(roles, role => map(range(0,2), i => { key: '${role.role}-${i+1}', zone: zonePair[i], role: role.role, subnet: role.subnet, profile: role.profile })))
var diskNames = ['data','redo_a','redo_b','recovery']
var disks = flatten(map(range(0,2), i => map(range(0, length(diskNames)), lun => { key: '${i+1}-${replace(diskNames[lun], '_', '-')}', zone: zonePair[i], kind: diskNames[lun], lun: lun })))
func digits(part string) bool => !empty(part) && reduce(range(0,length(part)),true,(ok,i) => ok && contains('0123456789',substring(part,i,1)))
func numericVersion(parts array) bool => length(parts) == 3 && reduce(parts,true,(ok,part) => ok && digits(part))
func galleryPath(parts array) bool => length(parts) == 13 && parts[?0] == '' && parts[?1] == 'subscriptions' && !empty(parts[?2]) && parts[?3] == 'resourcegroups' && !empty(parts[?4]) && parts[?5] == 'providers' && parts[?6] == 'microsoft.compute' && parts[?7] == 'galleries' && !empty(parts[?8]) && parts[?9] == 'images' && !empty(parts[?10]) && parts[?11] == 'versions'
func imageVersion(id string) string => galleryPath(split(toLower(id),'/')) && numericVersion(split(last(split(id, '/')), '.'))
  ? id
  : fail('Supply an immutable gallery image version for every role.')
resource nics 'Microsoft.Network/networkInterfaces@2024-05-01' = [for node in nodes: {
  name: '${prefix}-${node.key}-nic'
  location: location
  tags: resourceTags
  properties: { ipConfigurations: [{ name: 'private', properties: { subnet: { id: node.subnet }, privateIPAllocationMethod: 'Dynamic' } }] }
}]
resource volumes 'Microsoft.Compute/disks@2024-03-02' = [for disk in disks: {
  name: '${prefix}-${disk.key}'
  location: location
  zones: [disk.zone]
  sku: { name: 'Premium_LRS' }
  tags: union(resourceTags,{ OracleDisk: disk.kind })
  properties: {
    creationData: { createOption: 'Empty' }
    diskSizeGB: diskGiB[disk.kind] >= 4 && diskGiB[disk.kind] <= 32767 ? diskGiB[disk.kind] : fail('Choose a disk capacity from 4 to 32767 GiB.')
  }
}]
resource hosts 'Microsoft.Compute/virtualMachines@2024-11-01' = [for (node,i) in nodes: {
  name: '${prefix}-${node.key}'
  location: location
  zones: [node.zone]
  identity: { type: 'SystemAssigned' }
  tags: union(resourceTags,{ SAPRole: node.role })
  properties: {
    hardwareProfile: { vmSize: node.profile.size }
    osProfile: {
      computerName: '${prefix}-${node.key}'
      adminUsername: adminUsername
      linuxConfiguration: { disablePasswordAuthentication: true, ssh: { publicKeys: [{ path: '/home/${adminUsername}/.ssh/authorized_keys', keyData: sshPublicKey }] } }
    }
    storageProfile: {
      imageReference: { id: imageVersion(node.profile.image_id) }
      osDisk: { createOption: 'FromImage', caching: 'ReadWrite', managedDisk: { storageAccountType: 'Premium_LRS' } }
      dataDisks: node.role == 'database' ? map(range(0,4), lun => {
        lun: lun
        name: '${prefix}-${disks[(i % 2)*4 + lun].key}'
        createOption: 'Attach'
        caching: 'None'
        managedDisk: { id: resourceId('Microsoft.Compute/disks', '${prefix}-${disks[(i % 2)*4 + lun].key}') }
      }) : []
    }
    networkProfile: { networkInterfaces: [{ id: nics[i].id }] }
    diagnosticsProfile: { bootDiagnostics: { enabled: true } }
  }
  dependsOn: [volumes]
}]
resource metrics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = [for (node,i) in nodes: {
  scope: hosts[i]
  name: 'sap-oracle'
  properties: { workspaceId: logAnalyticsWorkspaceId, metrics: [{ category: 'AllMetrics', enabled: true }] }
}]
output hostIds object = toObject(nodes, node => node.key, node => resourceId('Microsoft.Compute/virtualMachines', '${prefix}-${node.key}'))
output oracleDiskLuns object = toObject(range(0,4), lun => diskNames[lun], lun => lun)
