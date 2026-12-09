using './main.bicep'

// Replace the example workload and object ID, then review the secondary storage region.
param workload = 'archivedemo'
param archive = {
  producerObjectId: '00000000-0000-0000-0000-000000000001'
  secondaryLocation: 'westus2'
  startPurge: false
}
