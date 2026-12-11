using './main.bicep'
param teamcenterFsc = {
  resourceGroup: 'rg-teamcenter'
  account: 'anf-fsc'
  location: 'eastus2'
  subnetId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/plm/subnets/netapp'
  prefix: 'cad'
  primaryPool: 'fsc'
  replicaPool: 'drpool'
  primaryZone: '1'
  replicaZone: '2'
  quotaGiB: 1024
}
