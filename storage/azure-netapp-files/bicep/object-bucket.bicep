@export()
@sealed()
type BucketSettings = {
  @minLength(3)
  @maxLength(63)
  name: string
  @minLength(2)
  path: string
  fqdn: string
  @minValue(1)
  uid: int
  @minValue(1)
  gid: int
  certificateVaultUri: string
  certificateName: string
  credentialsVaultUri: string
  credentialsSecret: string
  fabricWorkspaceId: string
  fabricGatewayId: string
}

param accountName string
param poolName string
param volumeName string
param settings BucketSettings

resource volume 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2026-08-01' existing = {
  name: '${accountName}/${poolName}/${volumeName}'
}

var segments = split(settings.path, '/')
var validDirectory = startsWith(settings.path, '/') && !endsWith(settings.path, '/') && !contains(settings.path, '//') && !contains(segments, '.') && !contains(segments, '..')

resource bucket 'Microsoft.NetApp/netAppAccounts/capacityPools/volumes/buckets@2026-08-01' = {
  parent: volume
  name: settings.name
  properties: {
    path: validDirectory ? settings.path : fail('Select a non-root absolute volume directory without traversal segments.')
    permissions: 'ReadOnly'
    fileSystemUser: { nfsUser: { userId: settings.uid, groupId: settings.gid } }
    server: { fqdn: settings.fqdn, onCertificateConflictAction: 'Fail' }
    akvDetails: {
      certificateAkvDetails: { certificateKeyVaultUri: settings.certificateVaultUri, certificateName: settings.certificateName }
      credentialsAkvDetails: { credentialsKeyVaultUri: settings.credentialsVaultUri, secretName: settings.credentialsSecret }
    }
  }
}
